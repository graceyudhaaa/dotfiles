import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

RowLayout {
    id: root

    spacing: Theme.workspaceSpacing

    Repeater {
        model: WorkspaceService.workspaces

        delegate: Rectangle {
            id: workspace

            required property var modelData

            implicitWidth: workspaceLabel.implicitWidth
                           + Theme.workspacePadding * 2

            implicitHeight: Theme.barHeight

            color: {
                if (modelData.active)
                    return Theme.workspaceActiveBackground

                if (modelData.urgent)
                    return Theme.workspaceUrgentBackground

                return "transparent"
            }

            Text {
                id: workspaceLabel

                anchors.centerIn: parent

                text: workspace.modelData.name

                color: {
                    if (workspace.modelData.active
                        || workspace.modelData.occupied
                        || workspace.modelData.urgent)

                        return Theme.foregroundColor

                    return Theme.workspaceEmptyForeground
                }

                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
            }

            // Active workspace underline
            Rectangle {
                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                }

                height: Theme.workspaceUnderlineHeight

                color: Theme.workspaceActiveUnderline
                visible: workspace.modelData.active
            }

            MouseArea {
                anchors.fill: parent

                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    WorkspaceService.switchTo(
                        workspace.modelData.index
                    )
                }

                onWheel: function(wheel) {
                    if (wheel.angleDelta.y > 0)
                        WorkspaceService.previous()

                    else if (wheel.angleDelta.y < 0)
                        WorkspaceService.next()
                }
            }
        }
    }
}
