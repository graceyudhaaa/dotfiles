pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

Singleton {
    id: root

    property var pinnedApps: Config.pinnedApps.slice()

    FileView {
        id: pinFile

        path: Quickshell.shellPath("data/pinned.json")
        blockLoading: true
        atomicWrites: true

        onSaveFailed: function(error) {
            console.warn("Failed to save pinned apps:", error)
        }
    }

    Component.onCompleted: {
        try {
            const saved = JSON.parse(pinFile.text())

            if (Array.isArray(saved))
                root.pinnedApps = saved

        } catch (error) {
            console.warn("Cannot load pinned apps:", error)
        }
    }

    function save() {
        pinFile.setText(
            JSON.stringify(pinnedApps, null, 4) + "\n"
        )
    }

    function isPinned(appId) {
        return pinnedApps.includes(appId)
    }

    function pin(appId) {
        if (isPinned(appId))
            return

        const apps = pinnedApps.slice()
        apps.push(appId)

        pinnedApps = apps
        save()
    }

    function unpin(appId) {
        pinnedApps = pinnedApps.filter(
            id => id !== appId
        )

        save()
    }

    function toggle(appId) {
        if (isPinned(appId))
            unpin(appId)
        else
            pin(appId)
    }

    function move(from, to) {
        const apps = pinnedApps.slice()

        if (from < 0 || from >= apps.length)
            return

        to = Math.max(
            0,
            Math.min(to, apps.length - 1)
        )

        if (from === to)
            return

        const moved = apps.splice(from, 1)[0]

        apps.splice(to, 0, moved)

        pinnedApps = apps
        save()
    }
}
