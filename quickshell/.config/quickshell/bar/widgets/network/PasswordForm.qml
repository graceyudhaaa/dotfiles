import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../.."

ColumnLayout {
    required property NetworkController controller

    id: form
    Connections {
        target: controller
        function onClearPassword() { passwordField.text = "" }
        function onFocusPassword() { passwordField.forceActiveFocus() }
    }
    Layout.fillWidth: true

    visible: controller.selectedSsid !== ""
             && controller.wifiEnabled
             && !controller.isEnterprise(controller.selectedSecurity)
             && !controller.isOpen(controller.selectedSecurity)
             && controller.connectionStage !== "saved"
             && !controller.busy

    Text {
        text: "Connect to " + controller.selectedSsid
        color: Theme.foregroundColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    TextField {
        id: passwordField

        Layout.fillWidth: true

        placeholderText: "Password (if required)"
        echoMode: TextInput.Password

        color: Theme.foregroundColor
        font.family: Theme.fontFamily

        background: Rectangle {
            radius: 6
            color: Theme.panelColor
            border.color: Theme.disabledColor
        }

        onAccepted: {
            controller.connectNetwork(
                controller.selectedSsid, text
            )

        }
    }

    RowLayout {
        Layout.fillWidth: true

        Button {
            text: "Cancel"

            onClicked: {
                controller.cancelSelection()
            }
        }

        Item {
            Layout.fillWidth: true
        }

        Button {
            text: "Connect"
            enabled: !controller.busy

            onClicked: {
                controller.connectNetwork(
                    controller.selectedSsid,
                    passwordField.text
                )

                
            }
        }
    }
}
