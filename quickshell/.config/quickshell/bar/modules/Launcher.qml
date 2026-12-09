import QtQuick
import Quickshell.Io
import ".."

Text {
    id: root

    text: ""
    color: Theme.primaryColor
    font.family: Theme.fontFamily
    font.pixelSize: 11

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        onClicked: menuProc.running = true
    }

    Process {
        id: menuProc

        command: [
            "sh", "-c",
            "rofi -modi drun,run,window,ssh -show drun -theme ~/.config/rofi/themes/tokyonight.rasi"
        ]
    }

    // Process {
    //     id: menuProc

    //     command: [
    //         "sh", "-c",
    //         `rofi -modi drun,run,window,ssh \
    //             -show drun \
    //             -theme ~/.config/rofi/themes/tokyonight.rasi \
    //             -theme-str 'window {
    //                 location: northwest;
    //                 anchor: northwest;
    //                 x-offset: 6px;
    //                 y-offset: 34px;
    //             }'`
    //     ]
    // }
}
