import Quickshell
import QtQuick

PanelWindow {
    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 40
    color: "#222222"

    Text {
        anchors.centerIn: parent
        text: "Hello from Quickshell"
        color: "white"
    }
}
