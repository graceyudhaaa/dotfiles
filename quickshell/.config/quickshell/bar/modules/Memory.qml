import QtQuick
import Quickshell.Io

Text {
    id: root

    property string memory: "..."

    text: " " + memory
    color: "#c8d3f5"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    Process {
        id: memoryProc

        command: [
            "sh", "-c",
            "free | awk '/Mem:/ {printf \"%d%%\", $3/$2*100}'"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.memory = text.trim()
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: memoryProc.running = true
    }
}
