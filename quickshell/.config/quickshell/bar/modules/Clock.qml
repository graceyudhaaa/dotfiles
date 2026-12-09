import Quickshell
import QtQuick

Text {
    id: clock

    color: "#82aaff"
    font.family: "JetBrainsMono Nerd Font"
    font.pixelSize: 12

    SystemClock {
        id: systemClock
        precision: SystemClock.Seconds
    }

    text: Qt.formatDateTime(
        systemClock.date,
        "ddd dd MMMM yyyy HH:mm:ss"
    )
}
