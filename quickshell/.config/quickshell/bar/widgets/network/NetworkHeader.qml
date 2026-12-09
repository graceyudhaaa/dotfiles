import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../.."

RowLayout {
    required property NetworkController controller

    Layout.fillWidth: true

    Text {
        text: "Network"
        color: Theme.foregroundColor

        font.family: Theme.fontFamily
        font.pixelSize: 16
        font.bold: true
    }

    Item {
        Layout.fillWidth: true
    }

    // Wi-Fi toggle
    Switch {
        id: wifiSwitch
        checked: controller.wifiEnabled
        enabled: !controller.busy

        onClicked: controller.toggleWifi()

        indicator: Rectangle {
            implicitWidth: 40
            implicitHeight: 22

            x: 0
            y: (parent.height - height) / 2

            radius: 11

            color: wifiSwitch.checked
                ? Theme.primaryColor
                : Theme.disabledColor

            Rectangle {
                width: 16
                height: 16
                radius: 8

                anchors.verticalCenter: parent.verticalCenter

                x: wifiSwitch.checked
                    ? parent.width - width - 3
                    : 3

                color: Theme.foregroundColor

                Behavior on x {
                    NumberAnimation {
                        duration: 150
                    }
                }
            }
        }
    }
}
