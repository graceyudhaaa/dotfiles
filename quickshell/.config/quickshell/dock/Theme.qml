pragma Singleton

import Quickshell
import QtQuick

Singleton {
    // Colors
    readonly property color backgroundColor: "#CC222436"
    readonly property color foregroundColor: "#c8d3f5"
    readonly property color primaryColor: "#82aaff"

    // Dimensions
    readonly property int dockHeight: 40
    readonly property int iconSize: 30
    readonly property int radius: 14
    readonly property int spacing: 8
    readonly property int padding: 12
    readonly property int bottomMargin: 1

    // Animation
    readonly property int animationDuration: 180

    // Auto-hide
    readonly property int activationHeight: 3
    readonly property int hideDelay: 400

    // Typography
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12

    // Hover animation
    readonly property real hoverScale: 2.5
    readonly property real magnificationRange: 2.0
    readonly property int hoverDuration: 150
    readonly property int magnificationSpace:
        Math.ceil(iconSize * Math.max(0, hoverScale - 1))

    // Launch animation
    readonly property int bounceHeight: 10
    readonly property int bounceDuration: 180

    // Running indicator
    readonly property int indicatorHeight: 3
    readonly property int indicatorWidth: 4
    readonly property int activeIndicatorWidth: 12

    // Context menu
    readonly property color menuBackground: "#F2222436"
    readonly property color menuBorder: "#444a73"
    readonly property color menuHover: "#343b58"
    readonly property color menuPressed: "#414868"
    readonly property color menuDisabled: "#636da6"
    readonly property color menuDanger: "#ff757f"

    readonly property int menuWidth: 200
    readonly property int menuRadius: 10
    readonly property int menuPadding: 6
    readonly property int menuItemHeight: 32
    readonly property int menuItemRadius: 5

    // System tray
    readonly property int trayIconSize: 22
    readonly property int traySpacing: 8
    readonly property real trayHoverScale: 1.20

    // Separator
    readonly property int separatorWidth: 1
    readonly property int separatorHeight: 28
    readonly property color separatorColor: "#444a73"
}
