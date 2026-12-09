import QtQuick
import QtQuick.Controls.Basic
import ".."

Menu {
    id: root

    popupType: Popup.Window

    width: Theme.menuWidth
    padding: Theme.menuPadding
    margins: 0
    spacing: 2

    background: Rectangle {
        color: Theme.menuBackground
        radius: Theme.menuRadius

        border {
            color: Theme.menuBorder
            width: 1
        }
    }

    delegate: StyledMenuItem {}
}
