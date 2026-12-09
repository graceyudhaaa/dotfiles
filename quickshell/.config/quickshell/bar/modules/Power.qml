import QtQuick
import "../../power" as PowerModule

Text {
    text: ""
    color: "#c8d3f5"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        onClicked: PowerModule.PowerService.open = true
    }
}
