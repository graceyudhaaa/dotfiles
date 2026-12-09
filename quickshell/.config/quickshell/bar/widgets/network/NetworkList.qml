import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../.."

ListView {
    required property NetworkController controller

    id: networkList
    signal forgetRequested(string ssid)

    Layout.fillWidth: true
    Layout.fillHeight: true

    visible: controller.wifiEnabled
    clip: true
    spacing: 4

    model: controller.networks

    delegate: Rectangle {
        id: networkItem

        required property string ssid
        required property int signal
        required property string security
        required property bool connected

        width: ListView.view.width
        height: 42
        radius: 6

        color: connected || hoverArea.containsMouse
            ? Theme.disabledColor
            : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8

            spacing: 10

            Text {
                text: controller.signalIcon(networkItem.signal)

                color: networkItem.connected
                    ? Theme.primaryColor
                    : Theme.foregroundColor

                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSize
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight

                    text: networkItem.ssid
                    color: Theme.foregroundColor

                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                Text {
                    text: networkItem.connected
                        ? "Connected"
                        : networkItem.signal + "% signal"

                    color: networkItem.connected
                        ? Theme.successColor
                        : Theme.foregroundColor

                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    opacity: 0.8
                }
            }

            Text {
                text: networkItem.connected
                    ? "󰄬"
                    : networkItem.security !== ""
                      && networkItem.security !== "--"
                        ? "󰌾"
                        : ""

                color: Theme.primaryColor
                font.family: Theme.fontFamily
            }
        }

        MouseArea {
            id: hoverArea

            anchors.fill: parent
            hoverEnabled: true

            enabled: !controller.busy

            cursorShape: Qt.PointingHandCursor

            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                    networkList.forgetRequested(networkItem.ssid)
                    return
                }
                if (networkItem.connected) {
                    controller.statusMessage = "Already connected"
                } else {
                    controller.selectNetwork(
                        networkItem.ssid,
                        networkItem.security
                    )
                }
            }
        }
    }
}
