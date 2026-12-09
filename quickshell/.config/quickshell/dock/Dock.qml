import Quickshell
import QtQuick
import QtQuick.Layouts
import "services"
import "components"

PanelWindow {
    id: root

    // The host window and the hover coordinate system must not depend on
    // the animated icon widths. Only the visible background/layout does.
    readonly property int appCount: WindowService.dockApps.length
    readonly property real iconPitch: Theme.iconSize + Theme.spacing
    readonly property real normalAppsWidth:
        appCount * Theme.iconSize + Math.max(0, appCount - 1) * Theme.spacing
    readonly property real normalDockWidth:
        Theme.padding * 2 + normalAppsWidth
        + (traySection.visible ? traySection.implicitWidth
            + (appCount > 0 ? Theme.spacing : 0) : 0)
    readonly property int magnificationReserve: Config.magnification
        ? Math.ceil(Math.min(appCount, 2 * Math.ceil(Theme.magnificationRange) + 1)
            * Theme.iconSize * Math.max(0, Theme.hoverScale - 1))
        : 0
    readonly property real normalDockLeft:
        (dockContainer.width - normalDockWidth) / 2
    readonly property real cursorX: dockHover.point.position.x
    property real lastHoverX: 0
    readonly property real magnificationCursorX:
        dockHover.hovered ? cursorX : lastHoverX

    onCursorXChanged: {
        if (dockHover.hovered)
            lastHoverX = cursorX
    }

    function magnificationFor(index) {
        if (!Config.magnification || (!dockHover.hovered && !menuOpen)
            || !revealed || dragging || Theme.magnificationRange <= 0)
            return 1.0

        // Use fixed slot centers, never animated item/layout geometry.
        const center = normalDockLeft + Theme.padding
            + Theme.iconSize / 2 + index * iconPitch
        const distance = Math.abs(magnificationCursorX - center) / iconPitch
        const influence = Math.max(0, 1 - distance / Theme.magnificationRange)
        return 1 + Math.max(0, Theme.hoverScale - 1) * influence * influence
    }

    function magnificationOffset(index) {
        let before = 0
        let total = 0
        for (let i = 0; i < appCount; i++) {
            const expansion = Theme.iconSize * (magnificationFor(i) - 1)
            total += expansion
            if (i < index)
                before += expansion
        }
        const own = Theme.iconSize * (magnificationFor(index) - 1)
        return before + own / 2 - total / 2
    }

    readonly property real totalMagnificationExpansion: {
        let total = 0
        for (let i = 0; i < appCount; i++)
            total += Theme.iconSize * (magnificationFor(i) - 1)
        return total
    }

    readonly property rect dockGeometry: {
        if (!root.screen)
            return Qt.rect(0, 0, 0, 0)

        const x = root.screen.x
            + (root.screen.width - normalDockWidth) / 2

        const y = root.screen.y
            + root.screen.height
            - Theme.dockHeight
            - Theme.bottomMargin

        return Qt.rect(
            x,
            y,
            normalDockWidth,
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
        Theme.bounceHeight + Theme.magnificationSpace + 12

    property bool dragging: false

    readonly property int expandedHeight:
        Theme.dockHeight
        + Theme.bottomMargin
        + animationSpace

    anchors {
        bottom: true
    }

    implicitWidth: Math.max(1, Math.ceil(normalDockWidth + magnificationReserve))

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

        if (revealed && !hideTimer.running)
            hideTimer.start()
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
                horizontalCenter: parent.horizontalCenter
            }

            // The mask changes on reveal/hide, never per animation frame.
            width: root.revealed ? dockContainer.width : root.normalDockWidth
            height: root.revealed
                ? Theme.dockHeight + Theme.bottomMargin + Theme.magnificationSpace
                : Theme.activationHeight
        }

        Rectangle {
            id: dockBackground

            anchors.horizontalCenter: parent.horizontalCenter
            width: dockLayout.implicitWidth
                + root.totalMagnificationExpansion + Theme.padding * 2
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
                        required property int index

                        appId: modelData
                        magnificationFactor: root.magnificationFor(index)
                        magnificationOffset: root.magnificationOffset(index)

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
                    id: traySection

                    transform: Translate {
                        x: root.totalMagnificationExpansion / 2

                        Behavior on x {
                            NumberAnimation {
                                duration: Theme.hoverDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    onMenuStateChanged: function(opened) {
                        root.menuOpen = opened
                    }
                }
            }
        }
    }
}
