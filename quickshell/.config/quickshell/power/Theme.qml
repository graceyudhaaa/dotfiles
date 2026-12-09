pragma Singleton

import Quickshell
import QtQuick

Singleton {
    readonly property color background: "#222436"
    readonly property color foreground: "#c8d3f5"
    readonly property color primary: "#82aaff"
    readonly property color secondary: "#828bb8"
    readonly property color borderColor: "#444a73"
    readonly property color hoverColor: "#343b58"
    readonly property color buttonColor: "#2f334d"

    readonly property color danger: "#ff757f"
    readonly property color warning: "#e0af68"
    readonly property color purple: "#c099ff"

    readonly property color overlay: "#99000000"

    readonly property string fontFamily: "JetBrainsMono Nerd Font"


    readonly property int dialogWidth: 500
    readonly property int buttonHeight: 100
    readonly property int iconSize: 32
    readonly property int dialogRadius: 16
    readonly property int buttonRadius: 10

    readonly property int fontSize: 13
    readonly property int spacing: 12
    readonly property int padding: 24
    readonly property int animationDuration: 150
}
