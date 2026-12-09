pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var workspaces: []
    property int activeWorkspace: 0
    property int workspaceCount: 0

    function refresh() {
        refreshTimer.restart()
    }

    function switchTo(index) {
        if (index < 0 || index >= workspaceCount)
            return

        Quickshell.execDetached([
            "wmctrl", "-s", String(index)
        ])
    }

    function next() {
        if (workspaceCount > 0)
            switchTo((activeWorkspace + 1) % workspaceCount)
    }

    function previous() {
        if (workspaceCount > 0)
            switchTo(
                (activeWorkspace - 1 + workspaceCount)
                % workspaceCount
            )
    }

    // Watch for workspace and window changes.
    Process {
        id: workspaceWatcher

        running: true

        command: [
            "stdbuf", "-oL",
            "xprop", "-root", "-spy",
            "_NET_CURRENT_DESKTOP",
            "_NET_NUMBER_OF_DESKTOPS",
            "_NET_DESKTOP_NAMES",
            "_NET_CLIENT_LIST",
            "_NET_ACTIVE_WINDOW"
        ]

        stdout: SplitParser {
            onRead: root.refresh()
        }
    }

    // Combine closely spaced X11 events.
    Timer {
        id: refreshTimer

        interval: 75
        repeat: false

        onTriggered: {
            if (workspaceProc.running)
                restart()
            else
                workspaceProc.running = true
        }
    }

    // Read workspace information.
    Process {
        id: workspaceProc

        running: true

        command: ["sh", "-c", `
            export LC_ALL=C

            wmctrl -d |
                awk '{
                    name = ""
                    for (i = 10; i <= NF; i++)
                        name = name (i == 10 ? "" : " ") $i

                    print "D|" $1 "|" $2 "|" name
                }'

            wmctrl -l |
                while read -r wid desktop rest; do
                    [ "$desktop" -lt 0 ] && continue

                    urgent=0

                    if xprop -id "$wid" _NET_WM_STATE \
                        WM_HINTS 2>/dev/null |
                        grep -Eq \
                        '_NET_WM_STATE_DEMANDS_ATTENTION|urgency hint'; then

                        urgent=1
                    fi

                    printf 'W|%s|%s\\n' "$desktop" "$urgent"
                done
        `]

        stdout: StdioCollector {
            onStreamFinished: {
                let desktops = []
                let windows = []

                for (let line of text.trim().split("\n")) {
                    const fields = line.split("|")

                    if (fields[0] === "D") {
                        const index = parseInt(fields[1])
                        const active = fields[2] === "*"

                        if (active)
                            root.activeWorkspace = index

                        desktops.push({
                            index: index,
                            name: fields.slice(3).join("|")
                                  || String(index + 1),
                            active: active,
                            occupied: false,
                            urgent: false
                        })
                    }

                    if (fields[0] === "W") {
                        windows.push({
                            desktop: parseInt(fields[1]),
                            urgent: fields[2] === "1"
                        })
                    }
                }

                for (let desktop of desktops) {
                    for (let window of windows) {
                        if (window.desktop === desktop.index) {
                            desktop.occupied = true

                            if (window.urgent)
                                desktop.urgent = true
                        }
                    }
                }

                root.workspaceCount = desktops.length
                root.workspaces = desktops
            }
        }
    }
}
