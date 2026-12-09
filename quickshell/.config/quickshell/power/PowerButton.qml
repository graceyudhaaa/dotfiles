import QtQuick
import QtQuick.Controls.Basic

Button {
    id: root

    property string iconText: ""
    property color accentColor: Theme.primary

    implicitHeight: Theme.buttonHeight
    implicitWidth: 100

    hoverEnabled: true

    background: Rectangle {
        radius: Theme.buttonRadius

        color: root.hovered || root.activeFocus
            ? Theme.hoverColor
            : Theme.buttonColor

        border.width: 1

        border.color: root.hovered || root.activeFocus
            ? root.accentColor
            : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.animationDuration
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.animationDuration
            }
        }
    }

    contentItem: Column {
        spacing: 10

        Item {
            width: parent.width
            height: Theme.iconSize + 12

            Text {
                anchors.centerIn: parent

                text: root.iconText
                color: root.accentColor

                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSize

                scale: root.hovered ? 1.15 : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.animationDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Text {
            width: parent.width

            text: root.text
            color: root.accentColor

            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize

            horizontalAlignment: Text.AlignHCenter
        }
    }
}
