// One coverflow row of the combined wallpaper picker (images or videos).
// Adapted from pocket-dots by diegoMalagrida (GPL-3.0).

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Caelestia.Config
import qs.components
import qs.services
import qs.utils

Item {
    id: root

    property var entries: []
    property string thumbsDir: ""
    property string kind: "image" // "image" or "video"
    property int currentIndex: 0
    property bool active: true
    property string emptyText: ""
    property int thumbVersion: 0

    // The coverflow was tuned for a 430 px tall row; the whole ListView is
    // scaled so the same look fits any row height on any screen.
    readonly property real baseH: 430
    readonly property real s: Math.max(0.1, height / baseH)

    signal applied(int index)
    signal activated(int index)
    signal pickRequested(int index)

    function thumbSource(index: int): string {
        if (index < 0 || index >= root.entries.length)
            return "";
        return `file://${root.thumbsDir}/${root.entries[index].name}.jpg`;
    }

    function originalSource(index: int): string {
        if (root.kind !== "image" || index < 0 || index >= root.entries.length)
            return "";
        return `file://${root.entries[index].path}`;
    }

    onCurrentIndexChanged: {
        if (carousel.currentIndex !== currentIndex)
            carousel.currentIndex = currentIndex;
    }

    ListView {
        id: carousel

        anchors.centerIn: parent
        width: Math.max(root.width, 1) / root.s
        height: root.baseH
        scale: root.s
        transformOrigin: Item.Center
        orientation: ListView.Horizontal
        model: root.entries
        clip: false
        cacheBuffer: 2500
        spacing: 0
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - slotW) / 2
        preferredHighlightEnd: (width + slotW) / 2
        highlightMoveDuration: 380
        highlightMoveVelocity: 3000
        snapMode: ListView.SnapToItem
        boundsBehavior: Flickable.StopAtBounds
        maximumFlickVelocity: 6000
        currentIndex: root.currentIndex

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

            Connections {
                target: root

                function onThumbVersionChanged(): void {
                    if (thumb.status !== Image.Ready) {
                        thumb.source = "";
                        Qt.callLater(() => {
                            thumb.source = root.thumbSource(slot.index);
                        });
                    }
                }
            }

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
                            if (status === Image.Error && root.kind === "image")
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
                        if (!root.active)
                            root.activated(slot.index);
                        else if (slot.ad < 0.5)
                            root.applied(slot.index);
                        else
                            root.pickRequested(slot.index);
                    }
                }
            }
        }
    }

    StyledText {
        anchors.centerIn: parent
        visible: root.entries.length === 0
        text: root.emptyText
        color: Colours.palette.m3onSurface
        font: Tokens.font.title.small
    }
}
