import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: root

    spacing: Theme.traySpacing

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: trayItem

            required property var modelData

            implicitWidth: Theme.trayIconSize
            implicitHeight: Theme.trayIconSize

            IconImage {
                anchors.fill: parent
                source: trayItem.modelData.icon
            }

            QsMenuAnchor {
                id: menuAnchor

                menu: trayItem.modelData.menu
                anchor.item: trayItem
            }

            MouseArea {
                anchors.fill: parent

                acceptedButtons: Qt.LeftButton
                               | Qt.RightButton
                               | Qt.MiddleButton

                cursorShape: Qt.PointingHandCursor

                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        if (trayItem.modelData.hasMenu)
                            menuAnchor.open()
                    } else if (mouse.button === Qt.MiddleButton) {
                        trayItem.modelData.secondaryActivate()
                    } else {
                        if (trayItem.modelData.onlyMenu)
                            menuAnchor.open()
                        else
                            trayItem.modelData.activate()
                    }
                }

                onWheel: function(wheel) {
                    trayItem.modelData.scroll(
                        wheel.angleDelta.y, false
                    )
                }
            }
        }
    }
}
