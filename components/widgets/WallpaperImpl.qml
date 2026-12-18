import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.Multimedia
import Caelestia.Shaders
import Caelestia.State
import qs.services
import "../../utils/WallpaperDirection.js" as WallpaperDirection

Item {
    id: root

    readonly property transitionShader shader: slideDirection !== 0 && !root.fxShow ? Shaders.directional : configuredShader
    readonly property transitionShader configuredShader: {
        CUtils.dependency(Config.background.wallpaperTransition);
        let transition = CUtils.enumToString(Config.background, "wallpaperTransition");
        if (!transition)
            return Shaders.crossfade;

        transition = transition[0].toLowerCase() + transition.slice(1);
        return Shaders[transition] ?? Shaders.crossfade;
    }

    property string source: Wallpapers.current
    property ShaderEffectSource currentCapture: capture1
    property real transitionProgress: 1
    property string previousSource: ""
    property int pendingDirection: 0
    property int slideDirection: 0
    property bool capturePending: false

    // Outline / contagion transition (wallfx). Maps come from scripts/wallfx.
    readonly property string fxScriptPath: Quickshell.shellPath("scripts/wallfx")
    // Both images and videos get the animation: videos are analysed and shown
    // through a representative frame (scripts/wallfx extracts and caches it).
    readonly property bool fxEligible: source !== ""
    property string fxKind: ""
    property bool fxResolved: false
    property bool fxMapsReady: false
    property string fxFieldSource: ""
    property string fxLineSource: ""
    property string fxOldPath: ""
    property string fxOldImage: ""
    property int fxGen: 0
    property bool fxShow: false
    property real fxProgress: 0
    property color fxEmber: "#ffb05a"
    property color fxInk: "#ffffff"
    property real fxSeed: 0
    function fxTexturesReady(): bool {
        const oldReady = root.fxOldPath === "" || (root.fxOldImage !== "" && (oldImg.status === Image.Ready || oldImg.status === Image.Error));
        return fxMapsReady && fieldImg.status === Image.Ready && lineImg.status === Image.Ready && oldReady;
    }

    function lifted(c): color {
        // A palette colour can be dark; the burning edge has to light up.
        return Qt.hsla(c.hslHue, Math.max(c.hslSaturation, 0.55), Math.min(Math.max(c.hslLightness, 0.62), 0.82), 1);
    }

    function mapCrop(iw: real, ih: real): vector4d {
        if (iw <= 0 || ih <= 0 || root.width <= 0 || root.height <= 0)
            return Qt.vector4d(0, 0, 1, 1);
        const ia = iw / ih;
        const sa = root.width / root.height;
        if (ia > sa) {
            const cw = sa / ia;
            return Qt.vector4d((1 - cw) / 2, 0, cw, 1);
        }
        const ch = ia / sa;
        return Qt.vector4d(0, (1 - ch) / 2, 1, ch);
    }

    function startFxLookup(): void {
        fxGen++;
        fxResolved = false;
        fxMapsReady = false;
        fxShow = false;
        fxProgress = 0;
        fxAnim.stop();
        fxTimeout.stop();
        if (!fxEligible) {
            fxResolved = true;
            return;
        }
        mapProc.running = false;
        mapProc.genAtStart = fxGen;
        mapProc.command = [root.fxScriptPath, "elige", root.source];
        mapProc.running = true;
        frameProc.running = false;
        frameProc.genAtStart = fxGen;
        fxOldImage = "";
        if (fxOldPath !== "") {
            frameProc.command = [root.fxScriptPath, "fotograma", fxOldPath];
            frameProc.running = true;
        }
        fxTimeout.restart();
    }

    function maybeStart(): void {
        if (capturePending || transitionProgress >= 1 || fxShow || fxAnim.running || transitionAnim.running)
            return;
        if (!live.ready || live.source !== source)
            return;
        if (fxEligible && !fxResolved)
            return;
        if (fxEligible && fxResolved && fxMapsReady) {
            // Wait for the map images to finish loading before deciding.
            if (!fxTexturesReady())
                return;
            startFx();
            return;
        }
        transitionAnim.start();
    }

    function startFx(): void {
        const pal = Colours.palette;
        root.fxEmber = root.lifted(pal.m3primary);
        root.fxInk = pal.m3onSurface;
        root.fxSeed = Math.random() * 100;
        root.fxProgress = 0;
        root.fxShow = true;
        fxAnim.duration = (root.fxKind === "perfil" ? 2000 : 1800) * Tokens.anim.durations.scale;
        fxAnim.start();
    }

    function finishFx(): void {
        root.fxShow = false;
        root.fxProgress = 1;
        root.transitionProgress = 1;
    }

    onSourceChanged: {
        fxOldPath = previousSource;
        pendingDirection = WallpaperDirection.selectDirection(previousSource, source, Wallpapers.list);
        previousSource = source;
        capturePending = true;
        transitionAnim.stop();
        startFxLookup();

        if (transitionProgress < 1) {
            currentCapture = currentCapture === capture1 ? capture2 : capture1;
            currentCapture.sourceItem = transition;
        } else {
            currentCapture.sourceItem = live;
        }

        currentCapture.visible = true;
        currentCapture.scheduleUpdate();
    }

    Component.onCompleted: {
        previousSource = source;
        live.source = source;
    }

    function finishCapture(capture: ShaderEffectSource): void {
        capture.visible = false;
        if (capture !== currentCapture)
            return;

        transition.from = capture;
        transitionProgress = 0;
        // Keep the previous shader/direction intact until its frame is captured.
        slideDirection = root.fxShow ? 0 : pendingDirection;
        live.source = source;
        capturePending = false;
        maybeStart();
    }

    NumberAnimation on transitionProgress {
        id: transitionAnim

        running: false
        duration: root.shader.duration * Tokens.anim.durations.scale
        easing: root.shader.easing
        to: 1
    }

    NumberAnimation on fxProgress {
        id: fxAnim

        running: false
        from: 0
        to: 1
        easing.type: Easing.Linear
        onFinished: root.finishFx()
    }

    Timer {
        id: fxTimeout

        interval: 31000
        onTriggered: {
            if (!root.fxResolved) {
                root.fxResolved = true;
                root.fxMapsReady = false;
                root.maybeStart();
            }
        }
    }

    Process {
        id: frameProc

        property int genAtStart: -1

        stdout: StdioCollector {
            id: frameOut
        }

        onExited: {
            if (frameProc.genAtStart !== root.fxGen)
                return;
            const lines = String(frameOut.text ?? "").trim().split("\n").filter(l => l.trim().length > 0);
            const p = lines.length ? lines[lines.length - 1].trim() : "";
            if (p !== "") {
                root.fxOldImage = p;
                oldImg.status === Image.Ready ? root.maybeStart() : null;
            } else {
                // No frame, treat the old path as ready-less so the switch
                // does not wait for the 31 s timeout.
                root.fxOldPath = "";
                root.maybeStart();
            }
        }
    }

    Process {
        id: mapProc

        property int genAtStart: -1

        stdout: StdioCollector {
            id: mapOut
        }

        onExited: {
            if (mapProc.genAtStart !== root.fxGen)
                return;
            const lines = String(mapOut.text ?? "").trim().split("\n").filter(l => l.trim().length > 0);
            const parts = (lines.length ? lines[lines.length - 1] : "").trim().split(/\s+/);
            if ((parts[0] === "perfil" || parts[0] === "contagio") && parts.length >= 3) {
                root.fxKind = parts[0];
                root.fxFieldSource = "file://" + parts[1];
                root.fxLineSource = "file://" + parts[2];
                root.fxMapsReady = true;
            }
            root.fxResolved = true;
            root.maybeStart();
        }
    }

    Image {
        id: fieldImg

        visible: false
        asynchronous: true
        cache: false
        smooth: root.fxKind === "perfil"
        source: root.fxFieldSource
        onStatusChanged: root.maybeStart()
    }

    Image {
        id: oldImg

        visible: false
        asynchronous: true
        cache: false
        source: root.fxOldPath !== "" && root.fxOldImage !== "" ? "file://" + root.fxOldImage : ""
        onStatusChanged: root.maybeStart()
    }

    Image {
        id: lineImg

        visible: false
        asynchronous: true
        cache: false
        source: root.fxLineSource
        onStatusChanged: root.maybeStart()
    }

    ShaderEffectSource {
        id: capture1

        anchors.fill: parent
        live: false
        visible: false

        onScheduledUpdateCompleted: root.finishCapture(this)
    }

    ShaderEffectSource {
        id: capture2

        anchors.fill: parent
        live: false
        visible: false

        onScheduledUpdateCompleted: root.finishCapture(this)
    }

    Visual {
        id: live

        anchors.fill: parent
        playing: PersistentState.wallpaperPlaying
        animate: false
        layer.enabled: true

        onReadyChanged: {
            if (ready && source === root.source && !root.capturePending)
                root.maybeStart();
        }
    }

    ShaderEffect {
        id: transition

        property Item from
        property Item to: live
        property real progress: root.transitionProgress
        property vector2d direction: root.slideDirection !== 0 ? Qt.vector2d(root.slideDirection, 0) : Qt.vector2d(0, 1)
        property real slideFade: root.slideDirection !== 0 ? 1 : 0

        anchors.fill: parent
        visible: !root.fxShow && root.transitionProgress < 1
        fragmentShader: root.shader.url
    }

    ShaderEffect {
        id: fx

        property Item to: live
        property var fieldTex: fieldImg
        property var lineTex: lineImg
        property var oldTex: oldImg
        property real t: root.fxProgress
        property real mode: root.fxKind === "perfil" ? 1 : 0
        property real sw: root.width
        property real sh: root.height
        property real fw: Math.max(fieldImg.implicitWidth, 1)
        property real fh: Math.max(fieldImg.implicitHeight, 1)
        property real lw: Math.max(lineImg.implicitWidth, 1)
        property real lh: Math.max(lineImg.implicitHeight, 1)
        property real glow: 0.9
        property real lineW: 1.5
        property real sdRange: 16
        property real seed: root.fxSeed
        property vector4d cropOld: root.mapCrop(oldImg.implicitWidth, oldImg.implicitHeight)
        property vector4d cropNew: root.mapCrop(fieldImg.implicitWidth, fieldImg.implicitHeight)
        property color ember: root.fxEmber
        property color ink: root.fxInk

        anchors.fill: parent
        visible: root.fxShow
        fragmentShader: Qt.resolvedUrl("../../assets/shaders/wallfx.v2.frag.qsb")
    }
}
