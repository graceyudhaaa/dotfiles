pragma Singleton

import Quickshell
import QtQuick

Singleton {
    readonly property bool autoHide: true
    readonly property bool magnification: true

    readonly property var pinnedApps: [
        "zen",
        "kitty",
        "thunar",
        "obsidian",
        "steam"
    ]
}
