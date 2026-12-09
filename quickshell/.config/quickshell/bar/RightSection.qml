import QtQuick
import QtQuick.Layouts
import "modules"

RowLayout {
    spacing: Theme.separatorSpacing

    Volume {}
    Separator {}

    Memory {}
    Separator {}

    CPU {}
    Separator {}

    Temperature {}
    Separator {}

    Battery {}
    Separator {}

    Network {}
    Separator {}

    Clipboard {}
    Separator {}

    // Tray {}
    // Separator {}

    Power {}
}
