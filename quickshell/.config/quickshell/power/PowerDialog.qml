import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: PowerService.open

    focusable: visible
    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore

    property var selectedAction: null

    readonly property var actions: [
        {
            label: "Shutdown",
            icon: "",
            color: Theme.danger,
            command: Config.shutdownCommand,
            confirm: Config.confirmShutdown
        },
        {
            label: "Restart",
            icon: "",
            color: Theme.warning,
            command: Config.restartCommand,
            confirm: Config.confirmRestart
        },
        {
            label: "Lock",
            icon: "",
            color: Theme.primary,
            command: Config.lockCommand,
            confirm: Config.confirmLock
        },
        {
            label: "Logout",
            icon: "",
            color: Theme.purple,
            command: Config.logoutCommand,
            confirm: Config.confirmLogout
        }
    ]

    function execute(action) {
        Quickshell.execDetached(action.command)
        PowerService.open = false
        selectedAction = null
    }

    function selectAction(action) {
        if (action.confirm)
            selectedAction = action
        else
            execute(action)
    }

    function cancel() {
        if (selectedAction !== null)
            selectedAction = null
        else
            PowerService.open = false
    }

    onVisibleChanged: {
        if (!visible)
            return

        Qt.callLater(function() {
            const window = dialog.Window.window

            if (window)
                window.requestActivate()

            dialog.forceActiveFocus()
        })
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut

        onActivated: root.cancel()
    }

    // Desktop dimming layer
    Rectangle {
        anchors.fill: parent
        color: Theme.overlay

        MouseArea {
            anchors.fill: parent
            onClicked: root.cancel()
        }
    }

    // Main dialog
    Rectangle {
        id: dialog

        anchors.centerIn: parent
        focus: true

        width: Theme.dialogWidth
        height: content.implicitHeight + Theme.padding * 2

        radius: Theme.dialogRadius
        color: Theme.background

        border.color: Theme.borderColor
        border.width: 1

        // Prevent clicks from reaching the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: content

            anchors.fill: parent
            anchors.margins: Theme.padding

            spacing: Theme.spacing

            Text {
                Layout.fillWidth: true

                text: root.selectedAction
                    ? root.selectedAction.label
                    : "End session"

                color: Theme.foreground

                font.family: Theme.fontFamily
                font.pixelSize: 22
                font.bold: true

                horizontalAlignment: Text.AlignHCenter
            }

            Text {
                Layout.fillWidth: true

                text: root.selectedAction
                    ? "Are you sure you want to continue?"
                    : "What would you like to do?"

                color: Theme.secondary

                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize

                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }

            // Main action grid
            GridLayout {
                visible: root.selectedAction === null

                Layout.fillWidth: true
                Layout.topMargin: 8

                columns: 4
                rowSpacing: Theme.spacing
                columnSpacing: Theme.spacing

                Repeater {
                    model: root.actions

                    delegate: PowerButton {
                        required property var modelData

                        Layout.fillWidth: true

                        text: modelData.label
                        iconText: modelData.icon
                        accentColor: modelData.color

                        onClicked: root.selectAction(modelData)
                    }
                }
            }

            // Confirmation view
            ColumnLayout {
                visible: root.selectedAction !== null

                Layout.fillWidth: true
                Layout.topMargin: 10

                spacing: 16

                Text {
                    Layout.alignment: Qt.AlignHCenter

                    text: root.selectedAction
                        ? root.selectedAction.icon
                        : ""

                    color: root.selectedAction
                        ? root.selectedAction.color
                        : Theme.foreground

                    font.family: Theme.fontFamily
                    font.pixelSize: 48
                }

                RowLayout {
                    Layout.fillWidth: true

                    spacing: Theme.spacing

                    PowerButton {
                        Layout.fillWidth: true

                        text: "Cancel"
                        iconText: "󰅖"
                        accentColor: Theme.foreground

                        onClicked: root.cancel()
                    }

                    PowerButton {
                        Layout.fillWidth: true

                        text: root.selectedAction
                            ? root.selectedAction.label
                            : ""

                        iconText: "󰄬"

                        accentColor: root.selectedAction
                            ? root.selectedAction.color
                            : Theme.primary

                        onClicked: {
                            if (root.selectedAction)
                                root.execute(root.selectedAction)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6

                height: 1
                color: Theme.borderColor
            }

            Text {
                Layout.fillWidth: true

                text: "ESC to cancel"
                color: Theme.secondary

                font.family: Theme.fontFamily
                font.pixelSize: 11

                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
