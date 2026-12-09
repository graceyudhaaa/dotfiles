import Quickshell
import QtQuick
import "modules"
import "services"

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: Theme.topMargin
        bottom: Theme.bottomMargin
    }

    implicitHeight: Theme.barHeight
    color: "transparent"

    visible: !Config.hideOnFullscreen || !FullscreenService.fullscreen

    Rectangle {
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
        }

        width: parent.width * Theme.barWidth
        height: parent.height
        radius: Theme.barRadius
        color: Theme.backgroundColor

        LeftSection {
            anchors.left: parent.left
            anchors.leftMargin: Theme.horizontalPadding
            anchors.verticalCenter: parent.verticalCenter
        }

        Clock {
            anchors.centerIn: parent
        }

        RightSection {
            anchors.right: parent.right
            anchors.rightMargin: Theme.horizontalPadding
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
