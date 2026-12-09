import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "network"

PanelWindow {
    id: root

    required property Item anchorItem

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + Theme.topMargin
             + Theme.bottomMargin + 8
        right: 10
    }

    implicitWidth: 340
    implicitHeight: 420

    focusable: true
    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore

    visible: false
    color: "transparent"


    property string forgetSsid: ""

    NetworkController {
        id: backend
        active: root.visible
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.forgetSsid !== "")
                root.forgetSsid = ""
            else
                root.visible = false
        }
    }

    onVisibleChanged: if (!visible) forgetSsid = ""

    Rectangle {
        anchors.fill: parent
        radius: Theme.barRadius
        color: Theme.backgroundColor

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            NetworkHeader { controller: backend }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.separatorColor
            }

            RowLayout {
                Layout.fillWidth: true
                visible: backend.wifiEnabled

                Text {
                    text: "Available networks"
                    color: Theme.foregroundColor

                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "󰑐"
                    color: Theme.primaryColor

                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        onClicked: backend.refresh()
                    }
                }
            }

            NetworkList {
                controller: backend
                onForgetRequested: function(ssid) {
                    root.forgetSsid = ssid
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true

                visible: !backend.wifiEnabled

                text: "󰤭\n\nWi-Fi is disabled"

                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                color: Theme.foregroundColor
                font.family: Theme.fontFamily
                font.pixelSize: 14
            }

            PasswordForm {
                controller: backend
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.forgetSsid !== ""

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Forget " + root.forgetSsid + "? Saved settings will be removed."
                    color: Theme.alertColor
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }

                RowLayout {
                    Button {
                        text: "Cancel"
                        onClicked: root.forgetSsid = ""
                    }
                    Button {
                        text: "Forget"
                        enabled: !backend.busy
                        onClicked: {
                            backend.forgetNetwork(root.forgetSsid)
                            root.forgetSsid = ""
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true

                visible: backend.statusMessage !== ""

                text: backend.statusMessage
                wrapMode: Text.WordWrap

                color: Theme.primaryColor
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }

            Button {
                Layout.fillWidth: true
                text: "Disconnect Wi-Fi"
                visible: backend.wifiEnabled
                enabled: !backend.busy
                onClicked: backend.disconnectWifi()
            }
        }
    }
}
