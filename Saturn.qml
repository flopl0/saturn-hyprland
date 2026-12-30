import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "Orbit.js" as OrbitMath

PanelWindow {
    id: panel
    property color accent: "white"
    visible: false
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "saturn"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WindowCache { id: cache }
    property real pending: 0
    property bool accepted: false
    property bool waiting: false

    property bool sliding: false
    property bool ignoreUntilLift: false

    property string finger: ""
    Process {
        running: Quickshell.env("SATURN_MOTION") === "1"
        command: ["python3", Quickshell.shellDir + "/motion.py"]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.trim().split(" ")
                const id = parts[0], value = parts[1]
                if (value === "release" || value === "cancel") {
                    if (id !== panel.finger) return
                    panel.finger = ""
                    panel.ignoreUntilLift = false
                    if (!panel.sliding) return
                    if (value === "cancel") panel.closeOrbit(false)
                    else if (panel.waiting) panel.accepted = true
                    else panel.settle()
                    return
                }
                const position = Number(value)
                if (!isFinite(position) || panel.ignoreUntilLift) return
                if (!panel.sliding) {
                    if (panel.visible || panel.waiting) return
                    panel.finger = id
                    panel.sliding = true
                    panel.start(position)
                } else if (panel.finger === id) {
                    if (panel.waiting) panel.pending = position
                    else orbit.follow(position)
                } else return
                edgeTimeout.restart()
            }
        }
    }
    function settle() {
        orbit.select(Math.round(orbit.phase))
        snap.restart()
    }
    Timer { id: snap; interval: 170; onTriggered: panel.closeOrbit(true) }

    function start(direction) {
        pending = direction
        accepted = false
        waiting = true
        clients.running = true
    }

    IpcHandler {
        target: "edge"
        function slide(event: string): void {
            if (event === "release" || event === "cancel") {
                if (panel.ignoreUntilLift) {
                    panel.ignoreUntilLift = false
                    edgeTimeout.stop()
                } else if (panel.sliding) {
                    if (event === "cancel") panel.closeOrbit(false)
                    else lift.restart()
                }
                return
            }
            if (event !== "right" && event !== "left") return
            if (panel.ignoreUntilLift) return
            if (panel.sliding) {
                panel.action(event === "left" ? "next" : "prev")
            } else {
                if (panel.visible || panel.waiting) return
                panel.sliding = true
                panel.start(event === "left" ? 1 : -1)
            }
            edgeTimeout.restart()
        }
    }
    // Allow a final slider step dispatched alongside the release to arrive.
    Timer { id: lift; interval: 30; onTriggered: panel.action("accept") }
    Timer {
        id: edgeTimeout
        interval: 15000
        onTriggered: {
            panel.ignoreUntilLift = false
            if (panel.sliding) panel.closeOrbit(false)
        }
    }
    function action(name) {
        if (name === "open") {
            if (sliding) closeOrbit(false)
            start(-1)
        } else if (name === "cancel") {
            closeOrbit(false)
        } else if (name === "accept") {
            if (waiting) accepted = true
            else closeOrbit(true)
        } else if (name === "next" || name === "prev") {
            const delta = name === "next" ? 1 : -1
            if (waiting) pending += delta
            else if (visible) orbit.step(delta)
        }
    }
    function closeOrbit(confirm) {
        const command = OrbitMath.focusCommand(confirm, orbit.cards[orbit.selected], Quickshell.env("SATURN_CENTER_SCRIPT"))
        snap.stop()
        lift.stop()
        sliding = false
        if (!ignoreUntilLift) edgeTimeout.stop()
        waiting = false
        visible = false
        orbit.reset()
        orbit.cards = []
        if (command) Quickshell.execDetached(command)
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "custom" && event.data.startsWith("saturn-")) {
                const action = event.data.slice(7)
                panel.action(action === "next" ? "prev" : action === "prev" ? "next" : action)
            }
        }
    }
    Process {
        id: clients
        command: Quickshell.env("SATURN_CANVAS") !== "1" ? ["hyprctl", "-j", "clients"]
                 : ["sh","-c","hyprctl --batch 'j/clients ; j/canvas-camera' | jq -esc 'select(length==2 and (.[0]|type)==\"array\" and (.[1]|type)==\"object\") | {clients:.[0], camera:.[1]}' 2>/dev/null || hyprctl -j clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!panel.waiting) return
                panel.waiting = false
                const tops = Hyprland.toplevels.values
                const monitor = Hyprland.focusedMonitor
                orbit.reset()
                let snapshot
                try {
                    snapshot = JSON.parse(text)
                } catch (error) {
                    console.warn("Saturn: invalid response from hyprctl", error)
                    panel.closeOrbit(false)
                    return
                }
                const rows = Array.isArray(snapshot) ? snapshot : snapshot.clients
                orbit.cards = OrbitMath.windows(rows).map(w => {
                    const rect = OrbitMath.windowRect(w, monitor, snapshot.camera)
                    const top = tops.find(t => t.address.replace(/^0x/,"") === w.address.slice(2))
                    return {address:w.address, title:w.title || w.class,
                            workspace:w.workspace.id, floating:w.floating, pinned:w.pinned,
                            canvas:OrbitMath.canvasMember(w),
                            x:rect.x, y:rect.y, w:rect.w, h:rect.h,
                            local:w.workspace.id === monitor?.activeWorkspace?.id,
                            icon:DesktopEntries.heuristicLookup(w.class)?.icon || w.class.toLowerCase(),
                            source:top?.wayland, snapshot:cache.lookup(top)}
                })
                if (!orbit.count) { panel.closeOrbit(false); return }
                if (panel.sliding) orbit.follow(panel.pending)
                else orbit.select(panel.pending)
                if (panel.accepted) panel.closeOrbit(true)
                else {
                    panel.screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
                    panel.visible = true
                    orbit.gather()
                }
            }
        }
    }
    Orbit {
        id: orbit
        edgeControl: panel.sliding
        accent: panel.accent
        anchors.fill: parent
        onFinish: confirm => {
            if (panel.sliding) panel.ignoreUntilLift = true
            panel.closeOrbit(confirm)
        }
    }
}
