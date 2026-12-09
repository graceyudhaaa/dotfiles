pragma Singleton

import Quickshell
import QtQuick

Singleton {
    // Network interface: "rofi" or "native"
    readonly property string networkMenu: "rofi"

    // Application launcher: "rofi" or "native"
    readonly property string launcher: "rofi"

    // Bar behaviour
    readonly property bool hideOnFullscreen: true
}
