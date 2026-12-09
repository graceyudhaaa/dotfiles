//@ pragma UseQApplication
//@ pragma IconTheme Vimix-White-dark

import QtQuick
import Quickshell
import "../bar" as BarModule

ShellRoot {
    BarModule.Bar {}
    Dock {}
}
