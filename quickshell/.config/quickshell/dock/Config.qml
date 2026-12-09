pragma Singleton

import Quickshell
import QtQuick

Singleton {
    // "never"       - Always visible
    // "auto"        - Hide when cursor leaves
    // "intelligent" - Hide when windows overlap

    readonly property string hideMode: "intelligent"

    readonly property bool autoHide:
        hideMode !== "never"
    readonly property bool magnification: true

    readonly property bool showSystemTray: true

    readonly property var pinnedApps: [
        "zen",
        "kitty",
        "thunar",
        "obsidian",
        "steam"
    ]
}
