pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

Singleton {
    id: root

    property var windows: []
    property string activeWindow: ""

    // Avoid resetting the Repeater whenever libwnck publishes a new
    // title, active state or geometry. Only publish a changed app list.
    property var dockApps: []

    function refreshDockApps() {
        let apps = PinService.pinnedApps.slice()

        // Keep active, unpinned apps in the dock while their windows exist.
        for (const appId of dockApps) {
            if (!apps.includes(appId) && windows.some(w => w.appId === appId))
                apps.push(appId)
        }
        for (const window of windows) {
            if (!apps.includes(window.appId))
                apps.push(window.appId)
        }

        // Apply the saved order to every currently visible icon, not only pins.
        const ordered = PinService.appOrder.filter(appId => apps.includes(appId))
        for (const appId of apps) {
            if (!ordered.includes(appId))
                ordered.push(appId)
        }
        apps = ordered

        if (apps.length === dockApps.length
            && apps.every((appId, index) => appId === dockApps[index]))
            return

        dockApps = apps
    }

    function moveDockApp(from, to) {
        const apps = dockApps.slice()
        if (from < 0 || from >= apps.length)
            return

        to = Math.max(0, Math.min(to, apps.length - 1))
        if (from === to)
            return

        const moved = apps.splice(from, 1)[0]
        apps.splice(to, 0, moved)
        dockApps = apps
        PinService.saveAppOrder(apps)
    }

    onWindowsChanged: refreshDockApps()
    Component.onCompleted: refreshDockApps()

    Connections {
        target: PinService
        function onPinnedAppsChanged() {
            root.refreshDockApps()
        }
        function onAppOrderChanged() {
            root.refreshDockApps()
        }
    }

    function resolveApp(windowClass, instance) {
        const candidates = [
            instance,
            windowClass
        ].filter(value => !!value)

        const entries = DesktopEntries.applications.values

        // Exact desktop entry ID
        for (const candidate of candidates) {
            const app = DesktopEntries.byId(candidate)

            if (app)
                return app.id
        }

        // Match StartupWMClass and desktop entry ID
        for (const candidate of candidates) {
            const normalized = candidate.toLowerCase()

            for (const app of entries) {
                if (
                    app.startupClass.toLowerCase() === normalized
                    || app.id.toLowerCase() === normalized
                ) {
                    return app.id
                }
            }
        }

        // Quickshell's heuristic matching
        for (const candidate of candidates) {
            const app = DesktopEntries.heuristicLookup(candidate)

            if (app)
                return app.id
        }

        return windowClass || instance
    }

    function overlaps(x, y, width, height) {
        return windows.some(function(window) {
            if (!window.visible || window.minimized)
                return false

            return (
                window.x < x + width
                && window.x + window.width > x
                && window.y < y + height
                && window.y + window.height > y
            )
        })
    }

    function windowsForApp(appId) {
        return windows.filter(
            window => window.appId === appId
        )
    }

    function isRunning(appId) {
        return windowsForApp(appId).length > 0
    }

    function isActive(appId) {
        return windowsForApp(appId).some(
            window => window.active
        )
    }

    function sendCommand(action, windowId) {
        if (!backend.running)
            return

        backend.write(JSON.stringify({
            action: action,
            id: windowId
        }) + "\n")
    }

    function focusWindow(windowId) {
        sendCommand("focus", windowId)
    }

    function minimizeWindow(windowId) {
        sendCommand("minimize", windowId)
    }

    function toggleWindow(windowId) {
        sendCommand("toggle", windowId)
    }

    function closeWindow(windowId) {
        sendCommand("close", windowId)
    }

    function cycleWindows(appId, direction = 1) {
        const matches = windowsForApp(appId).sort(
            (a, b) => Number(a.id) - Number(b.id)
        )

        if (matches.length === 0)
            return

        const current = matches.findIndex(
            window => window.active
        )

        const next = current === -1
            ? 0
            : (current + direction + matches.length)
                % matches.length

        focusWindow(matches[next].id)
    }

    Process {
        id: backend

        command: [
            "/usr/bin/python3",
            "-u",
            Quickshell.shellPath(
                "dock/scripts/window_backend.py"
            )
        ]

        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: function(line) {
                try {
                    const message = JSON.parse(line)

                    if (message.type !== "windows")
                        return

                    root.activeWindow =
                        message.activeWindow

                        root.windows = message.windows.map(
                            function(window) {
                                return {
                                    id: window.id,
                                    title: window.title,
                                    windowClass: window.windowClass,
                                    instance: window.instance,
                                    workspace: window.workspace,
                                    minimized: window.minimized,
                                    active: window.active,
                                    iconPath: window.iconPath,

                                    x: window.x,
                                    y: window.y,
                                    width: window.width,
                                    height: window.height,
                                    visible: window.visible,
                                    fullscreen: window.fullscreen,

                                    appId: root.resolveApp(
                                        window.windowClass,
                                        window.instance
                                    )
                                }
                            }
                        )
                } catch (error) {
                    console.warn(
                        "Window backend:", error, line
                    )
                }
            }
        }

        stderr: SplitParser {
            onRead: function(line) {
                console.warn("Window backend:", line)
            }
        }

        onExited: function(code, status) {
            console.warn(
                "Window backend exited:", code
            )
        }
    }
}
