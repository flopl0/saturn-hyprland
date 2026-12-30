import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "Orbit.js" as OrbitMath

// A mapped, input-transparent surface is needed for grabToImage. Map only
// during a snapshot, even when the switcher itself is closed.
PanelWindow {
    id: cache
    implicitWidth: 1
    implicitHeight: 1
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "saturn-cache"
    visible: sampling.running

    function lookup(top) {
        for (let i=0; i<entries.count; ++i) {
            const entry = entries.itemAt(i)
            if (entry && entry.modelData === top && entry.eligible) return entry
        }
        return null
    }
    readonly property bool canvasActive: Hyprland.toplevels.values.some(t =>
        t.workspace?.id === Hyprland.focusedWorkspace?.id && OrbitMath.canvasMember(t.lastIpcObject))
    onCanvasActiveChanged: if (canvasActive) schedule()
    function schedule() {
        if (cache.canvasActive) settle.restart()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "custom" && event.data === "workspace-mode-close")
                Hyprland.refreshToplevels()
        }
        function onActiveToplevelChanged() { cache.schedule() }
        function onFocusedWorkspaceChanged() { cache.schedule() }
    }
    // A canvas pan changes coordinates without a focus or workspace event.
    Timer {
        interval: 1100
        repeat: true
        running: cache.canvasActive && !sampling.running
        onTriggered: Hyprland.refreshToplevels()
    }
    Component.onCompleted: schedule()
    Timer {
        id: settle
        interval: 260
        onTriggered: {
            if (cache.canvasActive) sampling.restart()
        }
    }
    Timer { id: sampling; interval: 450 }
    Repeater {
        id: entries
        model: Hyprland.toplevels
        delegate: Loader {
            id: entry
            required property var modelData
            readonly property bool eligible: OrbitMath.canvasMember(modelData.lastIpcObject)
                && !modelData.lastIpcObject.tags?.includes("canvas-ignore")
            readonly property bool inView: eligible && OrbitMath.intersects(modelData.lastIpcObject, Hyprland.focusedMonitor)
            onInViewChanged: if (inView) cache.schedule()
            property var frame: null
            onEligibleChanged: {
                if (eligible) cache.schedule()
                else frame = null
            }
            // Keep only the scaled image once the short capture is over.
            x: 2
            active: sampling.running && inView
            sourceComponent: ScreencopyView {
                id: capture
                width: 420
                height: Math.max(1,Math.round(width*sourceSize.height/Math.max(1,sourceSize.width)))
                live: false
                captureSource: entry.modelData.wayland
                onHasContentChanged: if (hasContent) save.restart()
                Timer {
                    id: save
                    interval: 60
                    onTriggered: entry.remember(capture)
                }
            }
            function remember(view) {
                if (!eligible || !view.hasContent || view.sourceSize.width <= 0) return
                const scale = Math.min(1,420/view.sourceSize.width,320/view.sourceSize.height)
                const size = Qt.size(Math.max(1,Math.round(view.sourceSize.width*scale)),
                                     Math.max(1,Math.round(view.sourceSize.height*scale)))
                view.grabToImage(result => {
                    if (entry && entry.eligible && result.url.toString()) entry.frame = result
                }, size)
            }
        }
    }
}
