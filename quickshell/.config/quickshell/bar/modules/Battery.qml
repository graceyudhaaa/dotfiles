import QtQuick
import Quickshell.Io

Text {
    id: root

    property string battery: " --"

    text: battery
    color: "#c8d3f5"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    Process {
        id: batteryProc

        command: [
            "sh", "-c",
            "capacity=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); status=$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n \"$capacity\" ] && printf '%s %s%%' \"$( [ \"$status\" = Charging ] && echo '' || echo '' )\" \"$capacity\""
        ]

        stdout: StdioCollector {
            onStreamFinished: root.battery = text.trim() || " --"
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: batteryProc.running = true
    }
}
