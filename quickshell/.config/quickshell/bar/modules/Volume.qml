import Quickshell
import Quickshell.Io
import QtQuick

Text {
    id: root

    property string volume: "--"
    property bool muted: false

    text: muted ? "󰝟 muted" : "  " + volume
    color: muted ? "#ff757f" : "#c8d3f5"

    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    // Mouse interactions
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                pavucontrolProc.running = true
            } else if (mouse.button === Qt.LeftButton) {
                muteProc.running = true
            }
        }

        onWheel: function(wheel) {
            if (wheel.angleDelta.y > 0) {
                volumeUpProc.running = true
            } else if (wheel.angleDelta.y < 0) {
                volumeDownProc.running = true
            }
        }
    }

    // Retrieve current volume
    Process {
        id: volumeProc

        command: [
            "sh", "-c",
            "pactl get-sink-volume @DEFAULT_SINK@ | grep -o '[0-9]*%' | head -n1"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.volume = text.trim() || "--"
        }
    }

    // Retrieve mute status
    Process {
        id: muteStatusProc

        command: [
            "pactl", "get-sink-mute", "@DEFAULT_SINK@"
        ]

        stdout: StdioCollector {
            onStreamFinished: root.muted = text.trim().endsWith("yes")
        }
    }

    // Toggle mute
    Process {
        id: muteProc

        command: [
            "pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle"
        ]

        onExited: muteStatusProc.running = true
    }

    // Increase volume
    Process {
        id: volumeUpProc

        command: [
            "pactl", "set-sink-volume", "@DEFAULT_SINK@", "+5%"
        ]

        onExited: volumeProc.running = true
    }

    // Decrease volume
    Process {
        id: volumeDownProc

        command: [
            "pactl", "set-sink-volume", "@DEFAULT_SINK@", "-5%"
        ]

        onExited: volumeProc.running = true
    }

    // Open volume mixer
    Process {
        id: pavucontrolProc
        command: ["pavucontrol"]
    }

    // Periodically refresh
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: {
            volumeProc.running = true
            muteStatusProc.running = true
        }
    }
}
