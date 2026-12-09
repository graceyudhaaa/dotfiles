//@ pragma UseQApplication
//@ pragma IconTheme Vimix-White-dark

import Quickshell
import QtQuick
import "./bar" as BarModule
import "./dock" as DockModule
import "./power" as PowerModule

ShellRoot {
    BarModule.Bar {}
    DockModule.Dock {}
    PowerModule.PowerDialog {}
}
