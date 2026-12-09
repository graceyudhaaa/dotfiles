pragma Singleton

import Quickshell
import QtQuick

Singleton {
    // Colors
    readonly property color backgroundColor: "#CC222436"
    readonly property color foregroundColor: "#c8d3f5"
    readonly property color primaryColor: "#82aaff"
    readonly property color alertColor: "#ff757f"
    readonly property color warningColor: "#e0af68"
    readonly property color disabledColor: "#444a73"
    readonly property color panelColor: "#222436"
    readonly property color successColor: "#c3e88d"

    // Typography
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12
    readonly property int iconSize: 16

    // Bar dimensions
    readonly property int barHeight: 20
    readonly property real barWidth: 0.99
    readonly property int barRadius: 10

    // Margins
    readonly property int topMargin: 4
    readonly property int bottomMargin: 5
    readonly property int horizontalPadding: 10

    // Layout
    readonly property int spacing: 12

    // Separator
    readonly property color separatorColor: "#444a73"
    readonly property int separatorWidth: 1
    readonly property int separatorHeight: 12
    readonly property real separatorOpacity: 0.8
    readonly property int separatorSpacing: 6

    // System tray
    readonly property int trayIconSize: 14
    readonly property int traySpacing: 6

    readonly property int launcherIconSize: 10

    // Workspaces
    readonly property color workspaceActiveBackground: "#343b58"
    readonly property color workspaceActiveUnderline: primaryColor
    readonly property color workspaceUrgentBackground: alertColor
    readonly property color workspaceEmptyForeground: disabledColor
    readonly property int workspacePadding: 8
    readonly property int workspaceUnderlineHeight: 2
    readonly property int workspaceSpacing: 0
}
