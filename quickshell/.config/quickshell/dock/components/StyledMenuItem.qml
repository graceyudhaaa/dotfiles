import QtQuick
import QtQuick.Controls.Basic
import ".."

MenuItem {
    id: root

    property string iconText: ""
    property bool destructive: false
    property bool activeWindow: false

    implicitHeight: Theme.menuItemHeight

    leftPadding: 10
    rightPadding: 10

    hoverEnabled: true

    contentItem: Row {
        spacing: 10

        Text {
            visible: root.iconText !== ""
            width: visible ? 18 : 0

            anchors.verticalCenter: parent.verticalCenter

            text: root.iconText

            font.family: Theme.fontFamily
            font.pixelSize: 16

            color: label.color
        }

        Text {
            id: label

            width: parent.width
                - (root.iconText !== "" ? 28 : 0)

            anchors.verticalCenter: parent.verticalCenter

            text: root.text

            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize

            elide: Text.ElideRight

            color: {
                if (!root.enabled)
                    return Theme.menuDisabled

                if (root.destructive)
                    return Theme.menuDanger

                if (root.activeWindow)
                    return Theme.primaryColor

                return Theme.foregroundColor
            }
        }
    }

    background: Rectangle {
        radius: Theme.menuItemRadius

        color: {
            if (root.down)
                return Theme.menuPressed

            if (root.highlighted || root.hovered)
                return Theme.menuHover

            return "transparent"
        }

        Behavior on color {
            ColorAnimation {
                duration: 80
            }
        }
    }
}
