import Quickshell
import QtQuick
import QtQuick.Layouts
import "services"
import "components"

PanelWindow {
    id: root

    readonly property rect dockGeometry: {
        if (!root.screen)
            return Qt.rect(0, 0, 0, 0)

        const x = root.screen.x
            + (root.screen.width - root.width) / 2

        const y = root.screen.y
            + root.screen.height
            - Theme.dockHeight
            - Theme.bottomMargin

        return Qt.rect(
            x,
            y,
            root.width,
            Theme.dockHeight
        )
    }

    readonly property bool windowOverlapping:
        root.screen !== null
        && WindowService.overlaps(
            dockGeometry.x,
            dockGeometry.y,
            dockGeometry.width,
            dockGeometry.height
        )

    readonly property bool shouldHide:
        Config.hideMode === "auto"
        || (
            Config.hideMode === "intelligent"
            && windowOverlapping
        )

    readonly property bool keepVisible:
        dockHover.hovered
        || menuOpen
        || dragging

    property bool revealed: !Config.autoHide
    property bool menuOpen: false

    readonly property int animationSpace:
        Theme.bounceHeight + 12

    property bool dragging: false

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
        if (!shouldHide || keepVisible) {
            reveal()
            return
        }

        hideTimer.restart()
    }

    function updateVisibility() {
        if (!shouldHide || keepVisible)
            reveal()
        else
            scheduleHide()
    }

    onShouldHideChanged: updateVisibility()
    onKeepVisibleChanged: updateVisibility()

    Component.onCompleted: updateVisibility()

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
            if (root.shouldHide && !root.keepVisible)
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

                        onDraggingChangedState: function(dragging) {
                            root.dragging = dragging

                            if (dragging)
                                root.reveal()
                            else
                                root.scheduleHide()
                        }
                    }
                }

                TraySection {
                        onMenuStateChanged: function(opened) {
                            root.menuOpen = opened
                        }
                    }
            }
        }
    }
}
