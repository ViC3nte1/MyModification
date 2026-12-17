pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.widgets
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Wallpaper & style")

    // One entry per WallpaperTransition enum value, in enum order
    readonly property list<MenuItem> transitionItems: [
        MenuItem {
            text: Tr.tr("Chromatic bloom")
            value: WallpaperTransition.ChromaticBloom
        },
        MenuItem {
            text: Tr.tr("Colour distance")
            value: WallpaperTransition.ColourDistance
        },
        MenuItem {
            text: Tr.tr("Crossfade")
            value: WallpaperTransition.Crossfade
        },
        MenuItem {
            text: Tr.tr("Crosshatch")
            value: WallpaperTransition.Crosshatch
        },
        MenuItem {
            text: Tr.tr("Crosswarp")
            value: WallpaperTransition.Crosswarp
        },
        MenuItem {
            text: Tr.tr("Directional")
            value: WallpaperTransition.Directional
        },
        MenuItem {
            text: Tr.tr("Directional wipe")
            value: WallpaperTransition.DirectionalWipe
        },
        MenuItem {
            text: Tr.tr("Fade colour")
            value: WallpaperTransition.FadeColour
        },
        MenuItem {
            text: Tr.tr("Glitch")
            value: WallpaperTransition.Glitch
        },
        MenuItem {
            text: Tr.tr("Glitch displace")
            value: WallpaperTransition.GlitchDisplace
        },
        MenuItem {
            text: Tr.tr("Heat melt")
            value: WallpaperTransition.HeatMelt
        },
        MenuItem {
            text: Tr.tr("Ink splash")
            value: WallpaperTransition.InkSplash
        },
        MenuItem {
            text: Tr.tr("Inkwell drop")
            value: WallpaperTransition.InkwellDrop
        },
        MenuItem {
            text: Tr.tr("Iris")
            value: WallpaperTransition.Iris
        },
        MenuItem {
            text: Tr.tr("Morph")
            value: WallpaperTransition.Morph
        },
        MenuItem {
            text: Tr.tr("Parametric glitch")
            value: WallpaperTransition.ParametricGlitch
        },
        MenuItem {
            text: Tr.tr("Perlin")
            value: WallpaperTransition.Perlin
        },
        MenuItem {
            text: Tr.tr("Pixelate")
            value: WallpaperTransition.Pixelate
        },
        MenuItem {
            text: Tr.tr("Pixel fade wave")
            value: WallpaperTransition.PixelfadeWave
        },
        MenuItem {
            text: Tr.tr("Plasma flow")
            value: WallpaperTransition.PlasmaFlow
        },
        MenuItem {
            text: Tr.tr("Polka dots curtain")
            value: WallpaperTransition.PolkaDotsCurtain
        },
        MenuItem {
            text: Tr.tr("Puzzle right")
            value: WallpaperTransition.PuzzleRight
        },
        MenuItem {
            text: Tr.tr("Random squares")
            value: WallpaperTransition.RandomSquares
        },
        MenuItem {
            text: Tr.tr("Smoke")
            value: WallpaperTransition.Smoke
        },
        MenuItem {
            text: Tr.tr("Soft warp fade")
            value: WallpaperTransition.SoftWarpFade
        },
        MenuItem {
            text: Tr.tr("Voronoi shatter")
            value: WallpaperTransition.VoronoiShatter
        },
        MenuItem {
            text: Tr.tr("Zoom blur pull")
            value: WallpaperTransition.ZoomBlurPull
        }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ClipRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: {
                const screen = root.nState.screen;
                return implicitHeight / screen.height * screen.width;
            }
            implicitHeight: {
                const screen = root.nState.screen;
                const cWidth = root.cappedWidth;
                return Math.min(Math.round(cWidth * 0.4), cWidth / screen.width * screen.height);
            }

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Wallpaper disabled")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            WallpaperImpl {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            IconTextButton {
                icon: "wallpaper"
                text: Tr.tr("Wallpapers")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                disabled: !Config.background.wallpaperEnabled
                onClicked: root.nState.openSubPage(1) // Wallpaper page
            }

            IconTextButton {
                icon: "palette"
                text: Tr.tr("Colours")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                onClicked: root.nState.openSubPage(3) // Colours page
            }
        }

        SelectRow {
            first: true
            last: true
            label: Tr.tr("Transition")
            subtext: Tr.tr("Animation when the wallpaper changes")
            menuItems: root.transitionItems
            active: root.transitionItems.find(i => i.value === Config.background.wallpaperTransition)
            onSelected: item => GlobalConfig.background.wallpaperTransition = item.value
        }

        ToggleRow {
            first: true
            text: Tr.tr("Display wallpaper")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Transparency")
            // TRANSLATORS: %1/%2 = opacity values from 0 to 1 for the base surface and layered surfaces
            subtext: Tr.tr("Base %1, layers %2").arg(Colours.transparency.base).arg(Colours.transparency.layers)
            checked: Colours.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            text: Tr.tr("Dark theme")
            checked: !Colours.light
            onToggled: Colours.setMode(checked ? "dark" : "light")
        }
    }
}
