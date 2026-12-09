pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import ".."

Singleton {
    id: root

    property var pinnedApps: Config.pinnedApps.slice()
    property var appOrder: []

    FileView {
        id: pinFile

        path: Quickshell.shellPath("dock/data/pinned.json")
        blockLoading: true
        atomicWrites: true

        onSaveFailed: function(error) {
            console.warn("Failed to save pinned apps:", error)
        }
    }

    FileView {
        id: orderFile

        path: Quickshell.shellPath("dock/data/order.json")
        blockLoading: true
        atomicWrites: true

        onSaveFailed: function(error) {
            console.warn("Failed to save dock app order:", error)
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

        const orderText = orderFile.text()
        if (!orderText)
            return

        try {
            const savedOrder = JSON.parse(orderText)
            if (Array.isArray(savedOrder))
                root.appOrder = savedOrder
        } catch (error) {
            console.warn("Cannot load dock app order:", error)
        }
    }

    function save() {
        pinFile.setText(
            JSON.stringify(pinnedApps, null, 4) + "\n"
        )
    }

    function saveAppOrder(apps) {
        appOrder = apps.slice()
        orderFile.setText(
            JSON.stringify(appOrder, null, 4) + "\n"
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

}
