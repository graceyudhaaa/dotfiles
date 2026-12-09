import QtQuick
import Quickshell.Io

Text {
    id: root

    property string temperature: "..."

    text: " " + temperature
    color: "#e0af68"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    Process {
        id: temperatureProc

        command: [
            "sh", "-c",
            "for f in /sys/class/thermal/thermal_zone*/temp; do [ -r \"$f\" ] && { awk '{v=$1; if(v>1000)v/=1000; printf \"%.0f°C\",v}' \"$f\"; exit; }; done"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.temperature = text.trim()
        }
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: temperatureProc.running = true
    }
}
