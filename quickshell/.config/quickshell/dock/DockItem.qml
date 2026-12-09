import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls
import QtQml.Models
import "services"
import "components"

Item {
    id: root

    property real dragOffset: 0

    readonly property bool dragging: dragHandler.active

    signal draggingChangedState(bool dragging)

    z: dragging ? 100 : 0

    transform: Translate {
        x: root.dragOffset
    }

    required property string appId

    signal menuStateChanged(bool opened)

    readonly property string resolvedAppId:
        app ? app.id : appId

    readonly property bool pinned:
        PinService.isPinned(resolvedAppId)

    readonly property var app:
        DesktopEntries.byId(appId)
        ?? DesktopEntries.heuristicLookup(appId)

    readonly property var appWindows:
        WindowService.windowsForApp(appId)

    readonly property bool running:
        appWindows.length > 0

    readonly property bool active:
        WindowService.isActive(appId)

    property real bounceOffset: 0

    readonly property string iconSource: {
        // First priority: desktop entry icon
        if (app && app.icon) {
            if (app.icon.startsWith("/"))
                return "file://" + app.icon

            const source = Quickshell.iconPath(
                app.icon, true
            )

            if (source)
                return source
        }

        // Second priority: native X11 icon
        for (const window of root.appWindows) {
            if (window.iconPath)
                return "file://" + window.iconPath
        }

        // Last resort
        return Quickshell.iconPath(
            "application-x-executable", true
        )
    }

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.dockHeight

    function launch() {
        if (!app)
            return

        bounceAnimation.restart()
        app.execute()
    }

    function openMenuAbove(menu) {
        menu.popup(
            root,
            (root.width - menu.width) / 2,
            -menu.height - 8
        )
    }

    function activate() {
        const count = root.appWindows.length

        if (count === 0) {
            root.launch()
        } else if (count === 1) {
            WindowService.toggleWindow(
                root.appWindows[0].id
            )
        } else {
            WindowService.cycleWindows(root.appId, 1)
        }
    }

    // Application icon
    IconImage {
        id: appIcon

        anchors.centerIn: parent

        width: Theme.iconSize
        height: Theme.iconSize

        source: root.iconSource

        scale: root.dragging
            ? Theme.hoverScale
            : Config.magnification && mouseArea.containsMouse
                ? Theme.hoverScale
                : 1.0

        transform: Translate {
            y: root.bounceOffset
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.hoverDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    // Launch bounce animation
    SequentialAnimation {
        id: bounceAnimation

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: -Theme.bounceHeight
            duration: Theme.bounceDuration / 2
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: 0
            duration: Theme.bounceDuration / 2
            easing.type: Easing.InQuad
        }

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: -Theme.bounceHeight / 3
            duration: 80
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: 0
            duration: 80
            easing.type: Easing.InQuad
        }
    }

    // Running and active indicator
    Rectangle {
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 3
        }

        width: root.active
            ? Theme.activeIndicatorWidth
            : Theme.indicatorWidth

        height: Theme.indicatorHeight

        radius: 2
        color: Theme.primaryColor
        visible: root.running

        Behavior on width {
            NumberAnimation {
                duration: 120
            }
        }
    }

    DragHandler {
        id: dragHandler

        enabled: root.pinned

        target: null

        acceptedButtons: Qt.LeftButton

        xAxis.enabled: true
        yAxis.enabled: false

        onActiveTranslationChanged: {
            if (active)
                root.dragOffset = activeTranslation.x
        }

        onActiveChanged: {
            if (active) {
                root.draggingChangedState(true)
            } else {
                const from = PinService.pinnedApps.indexOf(
                    root.appId
                )

                const distance =
                    Theme.iconSize + Theme.spacing

                const offset = Math.round(
                    root.dragOffset / distance
                )

                root.dragOffset = 0
                root.draggingChangedState(false)

                if (offset !== 0 && from !== -1)
                    PinService.move(from, from + offset)
            }
        }
    }

    Behavior on dragOffset {
        enabled: !root.dragging

        NumberAnimation {
            duration: 120
            easing.type: Easing.OutCubic
        }
    }

    // Mouse interaction
    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true

        acceptedButtons: Qt.LeftButton
                       | Qt.MiddleButton
                       | Qt.RightButton

        cursorShape: Qt.PointingHandCursor

        onClicked: function(mouse) {
            switch (mouse.button) {
                case Qt.LeftButton:
                    root.activate()
                    break

                case Qt.MiddleButton:
                    root.launch()
                    break

                case Qt.RightButton:
                    root.openMenuAbove(contextMenu)
                    break
            }
        }

        onWheel: function(wheel) {
            if (wheel.angleDelta.y !== 0) {
                WindowService.cycleWindows(
                    root.appId,
                    wheel.angleDelta.y > 0 ? -1 : 1
                )
            }
        }
    }

    // Multiple-window selector
    StyledMenu {
        id: contextMenu

        width: 320

        onAboutToShow: root.menuStateChanged(true)
        onClosed: root.menuStateChanged(false)

        // List of opened windows
        Instantiator {
            model: root.appWindows

            delegate: StyledMenuItem {
                required property var modelData

                text: modelData.title || root.appId

                activeWindow:
                    modelData.id === WindowService.activeWindow

                iconText: activeWindow ? "" : ""

                onTriggered: {
                    WindowService.focusWindow(modelData.id)
                }
            }

            onObjectAdded: function(index, object) {
                contextMenu.insertItem(index, object)
            }

            onObjectRemoved: function(index, object) {
                contextMenu.removeItem(object)
            }
        }

        // Separate window list from application actions
        MenuSeparator {
            visible: root.running

            implicitHeight: visible ? 3 : 0

            contentItem: Rectangle {
                implicitHeight: 1
                color: Theme.menuBorder
            }
        }

        StyledMenuItem {
            text: root.pinned
                ? "Unpin from dock"
                : "Pin to dock"

            iconText: root.pinned ? "󰤱" : "󰐃"

            enabled: root.pinned || !!root.app

            onTriggered: {
                PinService.toggle(root.resolvedAppId)
            }
        }

        StyledMenuItem {
            text: "New window"
            iconText: "󰐕"

            enabled: !!root.app

            onTriggered: root.launch()
        }

        StyledMenuItem {
            text: "Minimize all"
            iconText: "󰖰"

            enabled: root.running

            onTriggered: {
                for (const win of root.appWindows)
                    WindowService.minimizeWindow(win.id)
            }
        }

        StyledMenuItem {
            text: "Close all windows"
            iconText: "󰅖"

            destructive: true
            enabled: root.running

            onTriggered: {
                for (const win of root.appWindows)
                    WindowService.closeWindow(win.id)
            }
        }
    }

    ToolTip.visible: mouseArea.containsMouse
                     && !contextMenu.visible

    ToolTip.delay: 600

    ToolTip.text: (root.app
        ? root.app.name
        : root.appId)
        + (root.appWindows.length > 1
            ? " (" + root.appWindows.length + " windows)"
            : "")
}
