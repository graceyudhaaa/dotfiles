import QtQuick
import QtQuick.Layouts
import "modules"

RowLayout {
    spacing: Theme.separatorSpacing

    Launcher {}

    Separator {}

    Workspaces {}

    Separator {}

    Storage {
        path: "/"
        label: "ROOT:"
    }

    Separator {}

    Storage {
        path: "/home"
        label: ":"
    }
}
