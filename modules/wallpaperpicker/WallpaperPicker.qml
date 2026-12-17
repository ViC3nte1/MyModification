// Wallpaper picker overlay: ilyamiro-style coverflow of cached thumbnails.
// Adapted from pocket-dots by diegoMalagrida (GPL-3.0):
// home/.config/quickshell/WallpaperPicker.qml
//
// Navigation follows the existing Super+Shift+Q/E keybinds (via IPC target
// "wallpicker"): Q/E opens the picker and shifts the selection left/right.
// Enter or a click on the centre card applies it. Esc closes.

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
    readonly property list<var> entries: {
        const wallDir = Paths.wallsdir;
        return (Wallpapers.list || [])
            .filter(w => w && w.parentDir === wallDir && /\.(jpg|jpeg|png|webp)$/i.test(w.name))
            .sort((a, b) => a.name.localeCompare(b.name));
    }
    readonly property int currentIndex: {
        for (let i = 0; i < entries.length; i++)
            if (entries[i].path === Wallpapers.current)
                return i;
        return -1;
    }

    function openPicker(): void {
        refreshThumbs();
        warmTransitions();
        const idx = root.currentIndex;
        carousel.currentIndex = idx >= 0 ? idx : 0;
        root.open = true;
        stage.forceActiveFocus();
    }

    function closePicker(): void {
        root.open = false;
    }

    function step(delta: int): void {
        if (!root.open)
            root.openPicker();
        if (root.entries.length === 0)
            return;
        const n = root.entries.length;
        carousel.currentIndex = ((carousel.currentIndex + delta) % n + n) % n;
        stage.forceActiveFocus();
    }

    function applyIndex(index: int): void {
        if (index < 0 || index >= root.entries.length)
            return;
        const path = root.entries[index].path;
        root.open = false;
        Wallpapers.setWallpaper(path);
    }

    function thumbSource(index: int): string {
        if (index < 0 || index >= root.entries.length)
            return "";
        const e = root.entries[index];
        return `file://${root.thumbsDir}/${e.name}.jpg`;
    }

    function originalSource(index: int): string {
        if (index < 0 || index >= root.entries.length)
            return "";
        return `file://${root.entries[index].path}`;
    }

    Process {
        id: thumbsProc

        command: ["bash", Quickshell.shellPath("scripts/wall-thumbs.sh"), Paths.wallsdir, root.thumbsDir]
    }

    property bool warmPending: false

    Process {
        id: warmProc

        command: [Quickshell.shellPath("scripts/wallfx"), "warm", Paths.wallsdir]

        onExited: {
            if (root.warmPending) {
                root.warmPending = false;
                warmProc.running = true;
            }
        }
    }

    // New wallpapers are prepared in the background as soon as they land in
    // the folder, so nothing has to be done by hand.
    FileView {
        path: Paths.wallsdir
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload();
            warmDebounce.restart();
        }
    }

    Timer {
        id: warmDebounce

        interval: 1500
        onTriggered: root.warmTransitions()
    }

    function refreshThumbs(): void {
        thumbsProc.running = false;
        thumbsProc.running = true;
    }

    function warmTransitions(): void {
        if (warmProc.running) {
            root.warmPending = true;
            return;
        }
        warmProc.running = true;
    }

    Component.onCompleted: {
        refreshThumbs();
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

            Behavior on opacity {
                NumberAnimation {
                    duration: root.open ? 180 : 110
                    easing.type: root.open ? Easing.OutCubic : Easing.InCubic
                }
            }

            Keys.onEscapePressed: root.closePicker()
            Keys.onLeftPressed: root.step(-1)
            Keys.onRightPressed: root.step(1)
            Keys.onReturnPressed: root.applyIndex(carousel.currentIndex)
            Keys.onEnterPressed: root.applyIndex(carousel.currentIndex)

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

            ListView {
                id: carousel

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 12
                height: 560
                orientation: ListView.Horizontal
                model: root.entries
                clip: false
                cacheBuffer: 2500
                spacing: 0
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - slotW) / 2
                preferredHighlightEnd: (width + slotW) / 2
                highlightMoveDuration: 420
                highlightMoveVelocity: 3000
                snapMode: ListView.SnapToItem
                boundsBehavior: Flickable.StopAtBounds
                maximumFlickVelocity: 6000

                readonly property real iw: 720
                readonly property real ih: 406
                readonly property real skew: -0.35
                readonly property real bw: 3
                readonly property real slotW: 360
                readonly property real sideBase: 0.56
                readonly property real imgW: iw + ih * Math.abs(skew) + 12

                delegate: Item {
                    id: slot
                    required property var modelData
                    required property int index

                    width: carousel.slotW
                    height: carousel.height

                    readonly property real d: (x + width / 2 - (carousel.contentX + carousel.width / 2)) / carousel.slotW
                    readonly property real ad: Math.abs(d)
                    readonly property real sc: ad <= 1 ? carousel.sideBase + (1 - carousel.sideBase) * Math.pow(1 - ad, 1.35) : carousel.sideBase * Math.pow(0.86, ad - 1)

                    z: Math.round(100 - ad * 10)
                    opacity: Math.max(0, Math.min(1, 1.15 - 0.34 * ad))

                    Item {
                        id: card

                        anchors.centerIn: parent
                        width: carousel.iw
                        height: carousel.ih
                        scale: slot.sc
                        transformOrigin: Item.Center
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, carousel.skew, 0, -carousel.skew * carousel.ih / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: Colours.palette.m3surfaceContainer
                            border.width: 1
                            border.color: Colours.palette.m3outlineVariant
                        }

                        Item {
                            anchors.fill: parent
                            anchors.margins: carousel.bw
                            clip: true

                            Image {
                                id: thumb

                                anchors.centerIn: parent
                                width: carousel.imgW
                                height: carousel.ih
                                fillMode: Image.PreserveAspectCrop
                                source: root.thumbSource(slot.index)
                                asynchronous: true
                                cache: true
                                mipmap: true
                                sourceSize: Qt.size(carousel.imgW, carousel.ih)

                                onStatusChanged: {
                                    if (status === Image.Error)
                                        source = root.originalSource(slot.index);
                                }

                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, -carousel.skew, 0, carousel.skew * carousel.ih / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (slot.ad < 0.5)
                                    root.applyIndex(slot.index);
                                else
                                    carousel.currentIndex = slot.index;
                            }
                        }
                    }
                }
            }

            // Current wallpaper name, readable over any background.
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Tokens.padding.extraLargeIncreased
                text: {
                    const idx = carousel.currentIndex;
                    if (idx < 0 || idx >= root.entries.length)
                        return "";
                    return root.entries[idx].name;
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
                text: Tr.tr("Super+Shift+Q/E: shift · Enter: apply · Esc: close")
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

            StyledText {
                anchors.centerIn: parent
                visible: root.entries.length === 0
                text: Tr.tr("No wallpapers in %1").arg(Paths.shortenHome(Paths.wallsdir))
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.small
            }
        }
    }
}
