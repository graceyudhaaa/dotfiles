import Quickshell
import Quickshell.Io
import QtQuick
import ".."
import "../widgets"

Text {
    id: root

    NetworkMenu {
        id: networkMenu
        anchorItem: root
    }

    property string connectionType: "disconnected"
    property int signalStrength: 0

    text: {
        if (connectionType === "ethernet")
            return "󰈀"

        if (connectionType === "wifi") {
            if (signalStrength < 25)
                return "󰤟"
            if (signalStrength < 50)
                return "󰤢"
            if (signalStrength < 75)
                return "󰤥"

            return "󰤨"
        }

        return "󰤭"
    }

    color: connectionType === "disconnected"
        ? Theme.alertColor
        : Theme.primaryColor

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize

    // Retrieve network status
    Process {
        id: networkProc

        command: ["sh", "-c", `
            export LC_ALL=C

            interface=$(ip route | awk '/default/ {print $5; exit}')

            wired=$(nmcli -t -f DEVICE,TYPE,STATE dev |
                awk -F: '$2=="ethernet" && $3=="connected" {print $1}')

            wifi=$(nmcli -t -f DEVICE,TYPE,STATE dev |
                awk -F: '$2=="wifi" && $3=="connected" {print $1; exit}')

            if [ -z "$interface" ]; then
                echo "disconnected:0"

            elif [ -n "$wired" ]; then
                echo "ethernet:0"

            elif [ -n "$wifi" ]; then
                signal=$(nmcli -t -f IN-USE,SIGNAL dev wifi list \
                    ifname "$wifi" --rescan no |
                    awk -F: '$1=="*" {print $2; exit}')

                echo "wifi:\${signal:-0}"

            else
                echo "disconnected:0"
            fi
        `]

        stdout: StdioCollector {
            onStreamFinished: {
                const result = text.trim().split(":")

                root.connectionType = result[0] || "disconnected"
                root.signalStrength = parseInt(result[1]) || 0
            }
        }
    }

    // Open Wi-Fi menu
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        onClicked: {
            if (Config.networkMenu === "rofi") {
                wifiProc.running = true
            } else {
                networkMenu.visible = !networkMenu.visible
            }
        }
    }

    Process {
        id: wifiProc

        command: [
            "bash",
            Quickshell.env("HOME") + "/.config/rofi/rofi-wifi.sh"
        ]
    }

    // Refresh network status
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: networkProc.running = true
    }
}
