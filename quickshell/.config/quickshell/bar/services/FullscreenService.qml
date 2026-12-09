pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string activeWindow: ""
    property bool fullscreen: false

    // Watch for active window changes
    Process {
        id: activeWindowWatcher

        running: true

        command: [
            "stdbuf", "-oL",
            "xprop", "-root", "-spy",
            "_NET_ACTIVE_WINDOW"
        ]

        stdout: SplitParser {
            onRead: function(line) {
                const match = line.match(/0x[0-9a-fA-F]+/)

                const windowId = match ? match[0] : ""

                if (windowId === root.activeWindow)
                    return

                root.activeWindow = windowId

                stateWatcher.running = false
                stateWatcherRestart.restart()
            }
        }
    }

    function watchActiveWindow() {
        if (activeWindow === "" || activeWindow === "0x0") {
            fullscreen = false
            return
        }

        if (stateWatcher.running) {
            if (stateWatcher.watchedWindow === activeWindow)
                return

            stateWatcher.running = false
            stateWatcherRestart.restart()
            return
        }

        stateWatcher.watchedWindow = activeWindow
        stateWatcher.command = [
            "stdbuf", "-oL",
            "xprop", "-spy",
            "-id", activeWindow,
            "_NET_WM_STATE"
        ]

        stateWatcher.running = true
    }

    // Watch the active window's fullscreen state
    Process {
        id: stateWatcher

        property string watchedWindow: ""

        stdout: SplitParser {
            onRead: function(line) {
                if (stateWatcher.watchedWindow === root.activeWindow) {
                    root.fullscreen =
                        line.includes("_NET_WM_STATE_FULLSCREEN")
                }
            }
        }

        onExited: {
            if (watchedWindow !== root.activeWindow)
                stateWatcherRestart.restart()
            else
                root.fullscreen = false
        }
    }

    Timer {
        id: stateWatcherRestart

        interval: 50
        repeat: false

        onTriggered: root.watchActiveWindow()
    }
}
