//@ pragma UseQApplication
//@ pragma IconTheme Vimix-White-dark

import QtQuick
import Quickshell

ShellRoot {
    Component.onCompleted: {
        for (const app of DesktopEntries.applications.values) {
            console.log(app.id, "|", app.name, "|", app.icon)
        }
    }
    Dock {}
}
