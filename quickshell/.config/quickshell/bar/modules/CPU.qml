import QtQuick
import Quickshell.Io

Text {
    id: root

    property string cpu: "..."

    text: " " + cpu
    color: "#c8d3f5"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    Process {
        id: cpuProc

        command: [
            "sh", "-c",
            "LC_ALL=C top -bn1 | awk -F'[, ]+' '/Cpu\\(s\\)/ {for(i=1;i<=NF;i++) if($i ~ /id/) {printf \"%d%%\", 100-$(i-1); exit}}'"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.cpu = text.trim()
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: cpuProc.running = true
    }
}
