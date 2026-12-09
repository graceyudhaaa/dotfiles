pragma Singleton

import Quickshell
import QtQuick

Singleton {
    // Available backends: "xfce", "systemd"
    readonly property string backend:
        Quickshell.env("QS_POWER_BACKEND") === "systemd"
            ? "systemd"
            : "xfce"

    readonly property var shutdownCommand:
        backend === "systemd"
            ? ["systemctl", "poweroff"]
            : ["xfce4-session-logout", "--halt"]

    readonly property var restartCommand:
        backend === "systemd"
            ? ["systemctl", "reboot"]
            : ["xfce4-session-logout", "--reboot"]

    readonly property var logoutCommand:
        ["xfce4-session-logout", "--logout"]

    readonly property var lockCommand:
        ["xflock4"]

    // Confirmation preferences
    readonly property bool confirmShutdown: true
    readonly property bool confirmRestart: true
    readonly property bool confirmLogout: true
    readonly property bool confirmLock: false
}
