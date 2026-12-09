import Quickshell
import QtQuick
import QtQuick.Layouts
import "services"

PanelWindow {
    id: root

    property bool revealed: !Config.autoHide
    property bool menuOpen: false

    readonly property int animationSpace:
        Theme.bounceHeight + 12

    readonly property int expandedHeight:
        Theme.dockHeight
        + Theme.bottomMargin
        + animationSpace

    anchors {
        bottom: true
    }

    implicitWidth: dockLayout.implicitWidth
                   + Theme.padding * 2

    implicitHeight: expandedHeight

    color: "transparent"

    aboveWindows: true
    focusable: false
    exclusionMode: ExclusionMode.Ignore

    mask: Region {
        item: inputRegion
    }

    function reveal() {
        hideTimer.stop()
        revealed = true
    }

    function scheduleHide() {
        if (Config.autoHide && !menuOpen)
            hideTimer.restart()
    }

    onMenuOpenChanged: {
        if (menuOpen)
            reveal()
        else if (!dockHover.hovered)
            scheduleHide()
    }

    Timer {
        id: hideTimer

        interval: Theme.hideDelay
        repeat: false

        onTriggered: {
            if (!dockHover.hovered && !root.menuOpen)
                root.revealed = false
        }
    }

    Item {
        id: dockContainer

        anchors.fill: parent
        clip: true

        HoverHandler {
            id: dockHover

            blocking: false

            onHoveredChanged: {
                if (hovered)
                    root.reveal()
                else
                    root.scheduleHide()
            }
        }

        // Controls the mouse-sensitive window region
        Item {
            id: inputRegion

            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }

            height: root.revealed
                ? root.expandedHeight
                : Theme.activationHeight
        }

        Rectangle {
            id: dockBackground

            width: parent.width
            height: Theme.dockHeight

            y: root.revealed
                ? dockContainer.height - height - Theme.bottomMargin
                : dockContainer.height

            radius: Theme.radius
            color: Theme.backgroundColor

            Behavior on y {
                NumberAnimation {
                    duration: Theme.animationDuration
                    easing.type: Easing.OutCubic
                }
            }

            RowLayout {
                id: dockLayout

                anchors.centerIn: parent
                spacing: Theme.spacing

                Repeater {
                    model: WindowService.dockApps

                    delegate: DockItem {
                        required property string modelData

                        appId: modelData

                        onMenuStateChanged: function(opened) {
                            root.menuOpen = opened
                        }
                    }
                }
            }
        }
    }
}
