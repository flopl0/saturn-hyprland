//@ pragma IconTheme breeze
import QtQuick
import Quickshell

FloatingWindow {
    implicitWidth: 1152
    implicitHeight: 720
    color: "#1d3151"
    Orbit {
        id: orbit
        anchors.fill: parent
        cards: [
            {title:"Blender", icon:"blender", tint:"#995430", ws:1},
            {title:"Музыка", icon:"spotify-launcher", tint:"#226f59", ws:2},
            {title:"Файлы", icon:"org.kde.dolphin", tint:"#236992", ws:1},
            {title:"Терминал", icon:"kitty", tint:"#764686", ws:3},
            {title:"Discord", icon:"discord", tint:"#4057bf", ws:2},
            {title:"Параметры", icon:"preferences-system", tint:"#536578", ws:4},
            {title:"Текстовый редактор", icon:"accessories-text-editor", tint:"#872f57", ws:1},
            {title:"Браузер", icon:"web-browser", tint:"#44649d", ws:5}
        ].map((w,i) => Object.assign(w,{x:(i%4)*288,y:Math.floor(i/4)*360+84,w:284,h:192}))
        Component.onCompleted: gather()
        onFinish: confirm => { console.log(confirm ? cards[selected].title : "Отмена"); Qt.quit() }
    }
    Timer {
        running: !!Quickshell.env("SATURN_SHOT")
        interval: 600
        onTriggered: orbit.grabToImage(img => { img.saveToFile(Quickshell.env("SATURN_SHOT")); Qt.quit() })
    }
}
