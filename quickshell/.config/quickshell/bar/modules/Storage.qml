import QtQuick
import Quickshell.Io
import ".."

Text {
    id: root

    required property string path
    required property string label

    property string available: "..."
    property int refreshInterval: 30000

    text: label + " " + available
    color: Theme.foregroundColor
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize

    Process {
        id: storageProc

        command: [
            "sh", "-c",
            "df -hP -- \"$1\" | awk 'NR==2 {print $4}'",
            "storage",
            root.path
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                root.available = text.trim() || "--"
            }
        }
    }

    Timer {
        interval: root.refreshInterval
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: storageProc.running = true
    }
}
