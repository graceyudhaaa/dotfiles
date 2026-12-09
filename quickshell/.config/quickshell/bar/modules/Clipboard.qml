import QtQuick
import Quickshell.Io

Text {
    text: ""
    color: "#c8d3f5"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        onClicked: clipboardProc.running = true
    }

    Process {
        id: clipboardProc
        command: ["diodon"]
    }
}
