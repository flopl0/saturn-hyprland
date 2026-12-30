import QtQuick
import Quickshell
import Quickshell.Wayland
import "Orbit.js" as OrbitMath

Item {
    id: scene
    property bool edgeControl: false
    property var cards: []
    property color accent: "white"
    property real phase: 0
    property int target: 0
    readonly property int count: cards.length
    readonly property int selected: OrbitMath.index(pointer.dragging || coast.running ? phase : target, count)
    readonly property real unit: Math.max(.01,1.3*Math.min(width/1280, height/900))
    signal finish(bool confirm)
    focus: true

    function reset() {
        coast.stop()
        turn.stop()
        pointer.dragging = false
        entrance.stop()
        assembled = 0
        phase = target = 0
    }
    function follow(position) {
        turn.stop()
        phase = position
        target = Math.round(position)
    }
    function select(n) {
        coast.stop()
        turn.stop()
        target = n

        turn.to = n
        turn.start()
    }
    function step(direction) {
        select((coast.running || pointer.dragging ? Math.round(phase) : target) + direction)
    }
    NumberAnimation { id: turn; target: scene; property: "phase"; duration: scene.edgeControl ? 155 : 310; easing.type: Easing.OutCubic }
    FrameAnimation {
        id: coast
        property real speed
        onTriggered: {
            const dt = Math.min(frameTime, .05)
            scene.phase += speed * dt
            speed *= Math.exp(-7 * dt)
            if (Math.abs(speed) < 1.3) scene.select(Math.round(scene.phase))
        }
    }
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) finish(false)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) finish(true)
        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) step(-1)
        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) step(1)
        else return
        e.accepted = true
    }
    property real assembled: 0
    property real spin: 0
    function gather() {
        spin = 0
        entrance.restart()
    }
    NumberAnimation {
        id: entrance
        target: scene; property: "assembled"; from: 0; to: 1
        duration: scene.edgeControl ? 270 : 480; easing.type: Easing.InOutCubic
    }
    FrameAnimation {
        running: !scene.edgeControl && scene.visible && scene.count > 1 && !pointer.pressed
        onTriggered: scene.spin = (scene.spin + Math.min(frameTime, .05)*.572) % (2*Math.PI)
    }
    Rectangle { anchors.fill: parent; color: "#16171c"; opacity: .48*scene.assembled }
    Item {
        x: scene.width/2
        y: scene.height/2
        Repeater {
            id: deck
            model: scene.cards
            delegate: Item {
                id: plane
                required property int index
                required property var modelData
                readonly property var pose: OrbitMath.pose(index,scene.count,scene.phase,scene.spin)
                readonly property real t: scene.assembled
                readonly property real ring: 1-pose.center
                readonly property real u: scene.unit
                readonly property real sourceW: modelData.w || 460*u
                readonly property real sourceH: modelData.h || 300*u
                readonly property real startX: (modelData.x ?? (scene.width-sourceW)/2)+sourceW/2-scene.width/2
                readonly property real startY: (modelData.y ?? (scene.height-sourceH)/2)+sourceH/2-scene.height/2
                readonly property real density: Math.min(1,Math.sqrt(7/Math.max(1,scene.count-1)))
                readonly property real fit: Math.min((250*pose.center+168*ring*density)*u/sourceW,
                                                     (182*pose.center+118*ring*density)*u/sourceH)
                readonly property real zoom: 1-t+t*fit
                width: sourceW*zoom
                height: sourceH*zoom
                z: pose.z*t + (index === 0 ? 250*(1-t) : 0)
                opacity: (modelData.local === false ? t : 1) * (1-t*ring*(.14-.00065*pose.z))

                // Project the plane's local axes through a pinhole camera.
                // W = 1 - Z/f. Keep Qt Quick stacking separate from clip-space Z.
                readonly property real cx: startX*(1-t)+pose.x*u*t
                readonly property real cy: startY*(1-t)+pose.y*u*t
                readonly property real pitch: .41*ring*t
                readonly property real yaw: pose.yaw*t
                readonly property real ax: Math.cos(yaw)
                readonly property real ay: Math.sin(yaw)*Math.sin(pitch)
                readonly property real by: Math.cos(pitch)
                readonly property real wx: Math.sin(yaw)/(1100*u)
                readonly property real wy: -Math.cos(yaw)*Math.sin(pitch)/(1100*u)
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        plane.ax, plane.ay, 0, plane.cx-(plane.ax*plane.width+plane.ay*plane.height)/2,
                        0, plane.by, 0, plane.cy-plane.by*plane.height/2,
                        0, 0, 1, 0,
                        plane.wx, plane.wy, 0, 1-plane.pose.z*plane.t/1100-(plane.wx*plane.width+plane.wy*plane.height)/2)
                }
                ScreencopyView {
                    id: preview
                    anchors.fill: parent
                    captureSource: plane.modelData.source || null
                    live: !hasContent || plane.pose.center > .5
                    onHasContentChanged: if (hasContent && plane.modelData.snapshot) save.restart()
                    Timer {
                        id: save
                        interval: 60
                        onTriggered: plane.modelData.snapshot?.remember(preview)
                    }
                }
                Image {
                    id: previous
                    anchors.fill: parent
                    visible: !preview.hasContent
                    source: plane.modelData.snapshot?.frame?.url ?? ""
                    cache: false
                    fillMode: Image.PreserveAspectFit
                }
                Rectangle {
                    anchors.fill: parent
                    visible: !preview.hasContent && previous.status !== Image.Ready
                    opacity: plane.modelData.source ? plane.t : 1
                    color: plane.modelData.tint || "#272930"
                    Image {
                        id: icon
                        anchors.centerIn: parent
                        width: Math.min(parent.width,parent.height)*.48; height: width
                        source: Quickshell.iconPath(plane.modelData.icon || "", true)
                    }
                    Text {
                        anchors.centerIn: parent; color: "white"; font.pixelSize: Math.max(1,icon.height*.8)
                        visible: icon.status === Image.Null || icon.status === Image.Error
                        text: plane.modelData.title.charAt(0).toUpperCase()
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(scene.accent, .45 + .35*plane.pose.center)
                    opacity: plane.t
                }
            }
        }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        property real startX
        property real lastX
        property double stamp
        property bool dragging
        onPressed: m => {
            startX = lastX = m.x
            stamp = Date.now()
            coast.speed = 0
        }
        onPositionChanged: m => {
            if (!pressed || (!dragging && Math.abs(m.x-startX)<5)) return
            dragging = true
            coast.stop()
            turn.stop()
            const now = Date.now()
            const delta = (m.x-lastX)/(180*scene.unit)
            scene.phase += delta
            coast.speed = Math.max(-14, Math.min(14, delta*1000/Math.max(8,now-stamp)))
            stamp = now
            lastX = m.x
        }
        onReleased: m => {
            if (dragging) {
                if (Date.now()-stamp < 80) coast.start()
                else scene.select(Math.round(scene.phase))
                dragging = false
                return
            }
            let hit = null
            for (let i=0; i<deck.count; i++) {
                const c = deck.itemAt(i)
                if (c.contains(c.mapFromItem(pointer,m.x,m.y)) && (!hit || hit.z<c.z)) hit=c
            }
            if (hit) scene.select(hit.index+scene.count*Math.round((scene.phase-hit.index)/scene.count))
        }
        onCanceled: { dragging = false; scene.select(Math.round(scene.phase)) }
        onWheel: w => {
            const d = w.angleDelta.y || w.angleDelta.x
            if (Math.abs(d)>=120) scene.step(-Math.sign(d))
            else if (d) {
                turn.stop()
                scene.phase -= d/120
                coast.speed = -d/12
                coast.restart()
            }
        }
    }
}
