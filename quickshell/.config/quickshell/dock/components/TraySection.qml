import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import ".."

RowLayout {
    id: root

    signal menuStateChanged(bool opened)

    visible: Config.showSystemTray && trayRepeater.count > 0

    spacing: Theme.traySpacing

    // Vertical separator
    Rectangle {
        Layout.preferredWidth: Theme.separatorWidth
        Layout.preferredHeight: Theme.separatorHeight
        Layout.alignment: Qt.AlignVCenter

        color: Theme.separatorColor
        radius: 1
    }

    // System tray icons
    Repeater {
        id: trayRepeater

        model: Config.showSystemTray
            ? SystemTray.items
            : null

        delegate: Item {
            id: trayItem

            required property SystemTrayItem modelData

            implicitWidth: Theme.trayIconSize
            implicitHeight: Theme.dockHeight

            IconImage {
                anchors.centerIn: parent

                width: Theme.trayIconSize
                height: Theme.trayIconSize

                source: trayItem.modelData.icon

                scale: mouseArea.containsMouse
                    ? Theme.trayHoverScale
                    : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.hoverDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // Application-provided context menu
            QsMenuAnchor {
                id: trayMenu

                menu: trayItem.modelData.menu

                anchor {
                    item: trayItem

                    edges: Edges.Top
                    gravity: Edges.Top

                    adjustment: PopupAdjustment.Flip
                }

                onVisibleChanged: {
                    root.menuStateChanged(visible)
                }
            }

            MouseArea {
                id: mouseArea

                anchors.fill: parent

                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                acceptedButtons: Qt.LeftButton
                               | Qt.MiddleButton
                               | Qt.RightButton

                onClicked: function(mouse) {
                    const item = trayItem.modelData

                    switch (mouse.button) {
                        case Qt.LeftButton:
                            if (item.onlyMenu && item.hasMenu)
                                trayMenu.open()
                            else
                                item.activate()

                            break

                        case Qt.MiddleButton:
                            item.secondaryActivate()
                            break

                        case Qt.RightButton:
                            if (item.hasMenu)
                                trayMenu.open()

                            break
                    }
                }

                onWheel: function(wheel) {
                    if (wheel.angleDelta.y !== 0) {
                        trayItem.modelData.scroll(
                            wheel.angleDelta.y,
                            false
                        )
                    }
                }
            }

            ToolTip.visible: mouseArea.containsMouse
                             && !trayMenu.visible

            ToolTip.delay: 600

            ToolTip.text:
                trayItem.modelData.tooltipTitle
                || trayItem.modelData.title
                || trayItem.modelData.id
        }
    }
}
