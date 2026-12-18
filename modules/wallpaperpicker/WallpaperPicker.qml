// Wallpaper picker overlay: two coverflow rows shown together, images on top
// and videos below. Adapted from pocket-dots by diegoMalagrida (GPL-3.0):
// home/.config/quickshell/WallpaperPicker.qml
//
// Super+Shift+W opens and closes the overlay. Left/Right shift the selection
// in the active row; Up/Down switch rows (the active row grows and brightens).
// Enter or a click on the centre card of the active row applies it. Esc closes.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.services
import qs.utils

Scope {
    id: root

    property bool open: false
    readonly property string thumbsDir: `${Paths.cache}/wallpaper-thumbs`
    readonly property string videoDir: `${Paths.pictures}/VideoWallpaper`
    readonly property string videoThumbsDir: `${Paths.cache}/video-thumbs`
    readonly property string videoScript: `${Paths.home}/.config/hypr/scripts/videowallpaper.sh`

    readonly property list<var> entries: {
        const wallDir = Paths.wallsdir;
        return (Wallpapers.list || [])
            .filter(w => w && w.parentDir === wallDir && /\.(jpg|jpeg|png|webp)$/i.test(w.name))
            .sort((a, b) => a.name.localeCompare(b.name));
    }
    property var videoEntries: []
    property int thumbVersion: 0
    property int imgIndex: 0
    property int vidIndex: 0
    property int activeRow: 0 // 0 = images (top), 1 = videos (bottom)

    function findIndex(list, path: string): int {
        for (let i = 0; i < list.length; i++)
            if (list[i].path === path)
                return i;
        return -1;
    }

    function clampIndices(): void {
        if (root.imgIndex >= root.entries.length)
            root.imgIndex = 0;
        if (root.imgIndex < 0)
            root.imgIndex = 0;
        if (root.vidIndex >= root.videoEntries.length)
            root.vidIndex = 0;
        if (root.vidIndex < 0)
            root.vidIndex = 0;
    }

    function openPicker(): void {
        refreshThumbs();
        refreshVideos();
        warmTransitions();
        const cur = Wallpapers.current ?? "";
        root.activeRow = /\.(mp4|webm|mkv|mov|m4v)$/i.test(cur) ? 1 : 0;
        const ii = root.findIndex(root.entries, cur);
        if (ii >= 0)
            root.imgIndex = ii;
        const vi = root.findIndex(root.videoEntries, cur);
        if (vi >= 0)
            root.vidIndex = vi;
        root.clampIndices();
        imgRow.currentIndex = root.imgIndex;
        vidRow.currentIndex = root.vidIndex;
        root.open = true;
        stage.forceActiveFocus();
    }

    function closePicker(): void {
        root.open = false;
    }

    function setRow(row: int): void {
        root.activeRow = row;
        stage.forceActiveFocus();
    }

    function step(delta: int): void {
        if (!root.open)
            root.openPicker();
        if (root.activeRow === 0) {
            const n = root.entries.length;
            if (n === 0)
                return;
            root.imgIndex = ((root.imgIndex + delta) % n + n) % n;
            imgRow.currentIndex = root.imgIndex;
        } else {
            const n = root.videoEntries.length;
            if (n === 0)
                return;
            root.vidIndex = ((root.vidIndex + delta) % n + n) % n;
            vidRow.currentIndex = root.vidIndex;
        }
        stage.forceActiveFocus();
    }

    function selectInRow(row: int, index: int): void {
        root.activeRow = row;
        if (row === 0) {
            root.imgIndex = index;
            imgRow.currentIndex = index;
        } else {
            root.vidIndex = index;
            vidRow.currentIndex = index;
        }
        stage.forceActiveFocus();
    }

    function applyIndex(row: int, index: int): void {
        const list = row === 0 ? root.entries : root.videoEntries;
        if (index < 0 || index >= list.length)
            return;
        const path = list[index].path;
        root.open = false;
        if (row === 0) {
            Wallpapers.setWallpaper(path);
        } else {
            Quickshell.execDetached([root.videoScript, "set", path]);
        }
    }

    function refreshThumbs(): void {
        imgThumbsProc.running = false;
        imgThumbsProc.running = true;
        vidThumbsProc.running = false;
        vidThumbsProc.running = true;
    }

    function refreshVideos(): void {
        vidListProc.running = false;
        vidListProc.running = true;
    }

    property bool warmPending: false

    function warmTransitions(): void {
        if (warmProc.running) {
            root.warmPending = true;
            return;
        }
        warmProc.running = true;
    }

    Process {
        id: imgThumbsProc

        command: ["bash", Quickshell.shellPath("scripts/wall-thumbs.sh"), Paths.wallsdir, root.thumbsDir]

        onExited: root.thumbVersion++
    }

    Process {
        id: vidThumbsProc

        command: ["bash", Quickshell.shellPath("scripts/wall-thumbs.sh"), root.videoDir, root.videoThumbsDir]

        onExited: root.thumbVersion++
    }

    Process {
        id: vidListProc

        command: ["bash", "-c", "find \"$1\" -maxdepth 1 -type f \\( -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' -o -iname '*.m4v' \\) -printf '%f\\n' | sort", "bash", root.videoDir]

        stdout: StdioCollector {
            id: vidListOut
        }

        onExited: {
            const names = String(vidListOut.text ?? "").split("\n").map(s => s.trim()).filter(s => s.length > 0);
            root.videoEntries = names.map(n => ({
                name: n,
                path: `${root.videoDir}/${n}`
            }));
            const vi = root.findIndex(root.videoEntries, Wallpapers.current ?? "");
            if (vi >= 0) {
                root.vidIndex = vi;
                vidRow.currentIndex = vi;
            } else {
                root.clampIndices();
                vidRow.currentIndex = root.vidIndex;
            }
        }
    }

    Process {
        id: warmProc

        command: [Quickshell.shellPath("scripts/wallfx"), "warm", Paths.wallsdir, root.videoDir]

        onExited: {
            if (root.warmPending) {
                root.warmPending = false;
                warmProc.running = true;
            }
        }
    }

    // New wallpapers and videos are prepared as soon as they land in their
    // folder, so nothing has to be done by hand.
    FileView {
        path: Paths.wallsdir
        watchChanges: true
        printErrors: false

        onFileChanged: {
            reload();
            warmDebounce.restart();
        }
    }

    FileView {
        path: root.videoDir
        watchChanges: true
        printErrors: false

        onFileChanged: {
            reload();
            warmDebounce.restart();
            vidRefreshDebounce.restart();
        }
    }

    Timer {
        id: warmDebounce

        interval: 1500

        onTriggered: {
            root.warmTransitions();
            root.refreshThumbs();
        }
    }

    Timer {
        id: vidRefreshDebounce

        interval: 800

        onTriggered: root.refreshVideos()
    }

    Component.onCompleted: {
        refreshThumbs();
        refreshVideos();
        warmTransitions();
    }

    IpcHandler {
        target: "wallpicker"

        function toggle(): void {
            if (root.open)
                root.closePicker();
            else
                root.openPicker();
        }

        function close(): void {
            root.closePicker();
        }

        function next(): void {
            root.step(1);
        }

        function prev(): void {
            root.step(-1);
        }

        function state(): string {
            return root.open ? "open" : "closed";
        }
    }

    StyledWindow {
        id: win

        screen: ShellState.forActive()?.modelData ?? Screens.screens[0]
        name: "wallpaper-picker"
        visible: root.open || stage.opacity > 0
        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        Item {
            id: stage

            anchors.fill: parent
            focus: true
            opacity: root.open ? 1 : 0

            readonly property real activeH: height * 0.44
            readonly property real inactiveH: height * 0.285
            readonly property real rowGap: height * 0.015

            Behavior on opacity {
                NumberAnimation {
                    duration: root.open ? 180 : 110
                    easing.type: root.open ? Easing.OutCubic : Easing.InCubic
                }
            }

            Keys.onEscapePressed: root.closePicker()
            Keys.onLeftPressed: root.step(-1)
            Keys.onRightPressed: root.step(1)
            Keys.onUpPressed: root.setRow(0)
            Keys.onDownPressed: root.setRow(1)
            Keys.onReturnPressed: root.activeRow === 0 ? root.applyIndex(0, root.imgIndex) : root.applyIndex(1, root.vidIndex)
            Keys.onEnterPressed: root.activeRow === 0 ? root.applyIndex(0, root.imgIndex) : root.applyIndex(1, root.vidIndex)

            WheelHandler {
                onWheel: e => {
                    if (e.angleDelta.y > 0 || e.angleDelta.x > 0)
                        root.step(-1);
                    else
                        root.step(1);
                }
            }

            MouseArea {
                anchors.fill: parent
                z: -1
                onClicked: root.closePicker()
            }

            Item {
                id: rowsBox

                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: imgWrap.height + stage.rowGap + vidWrap.height
                y: (stage.height - height) / 2 - stage.height * 0.025

                Item {
                    id: imgWrap

                    width: parent.width
                    height: root.activeRow === 0 ? stage.activeH : stage.inactiveH
                    z: root.activeRow === 0 ? 2 : 1

                    Behavior on height {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    PickerRow {
                        id: imgRow

                        anchors.fill: parent
                        entries: root.entries
                        thumbsDir: root.thumbsDir
                        kind: "image"
                        active: root.activeRow === 0
                        currentIndex: root.imgIndex
                        thumbVersion: root.thumbVersion
                        emptyText: Tr.tr("No wallpapers in %1").arg(Paths.shortenHome(Paths.wallsdir))
                        opacity: root.activeRow === 0 ? 1 : 0.5

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 220
                            }
                        }

                        onApplied: index => root.applyIndex(0, index)
                        onActivated: index => root.selectInRow(0, index)
                        onPickRequested: index => root.selectInRow(0, index)
                    }
                }

                Item {
                    id: vidWrap

                    width: parent.width
                    y: imgWrap.height + stage.rowGap
                    height: root.activeRow === 1 ? stage.activeH : stage.inactiveH
                    z: root.activeRow === 1 ? 2 : 1

                    Behavior on height {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    PickerRow {
                        id: vidRow

                        anchors.fill: parent
                        entries: root.videoEntries
                        thumbsDir: root.videoThumbsDir
                        kind: "video"
                        active: root.activeRow === 1
                        currentIndex: root.vidIndex
                        thumbVersion: root.thumbVersion
                        emptyText: Tr.tr("No videos in %1").arg(Paths.shortenHome(root.videoDir))
                        opacity: root.activeRow === 1 ? 1 : 0.5

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 220
                            }
                        }

                        onApplied: index => root.applyIndex(1, index)
                        onActivated: index => root.selectInRow(1, index)
                        onPickRequested: index => root.selectInRow(1, index)
                    }
                }
            }

            // Active selection name, readable over any background.
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Tokens.padding.extraLargeIncreased
                text: {
                    if (root.activeRow === 0) {
                        const e = root.entries[root.imgIndex];
                        return e ? e.name : "";
                    }
                    const v = root.videoEntries[root.vidIndex];
                    return v ? v.name : "";
                }
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.large
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowBlur: 1.0
                    blurMax: 16
                    shadowVerticalOffset: 0
                }
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Tokens.padding.largeIncreased
                text: Tr.tr("←/→: select · ↑/↓: switch row · Enter: apply · Esc: close")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowBlur: 1.0
                    blurMax: 16
                    shadowVerticalOffset: 0
                }
            }
        }
    }
}
