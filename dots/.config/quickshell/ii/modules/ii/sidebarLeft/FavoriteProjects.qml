pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root
    readonly property var settings: Persistent.states.sidebar.work

    function absolutePath(path) {
        return path.startsWith("~/") ? Directories.home + path.slice(1) : path;
    }

    function addProject() {
        const path = pathInput.text.trim().replace(/(.+)\/+$/, "$1");
        if (!path.startsWith("/") && !path.startsWith("~/")) {
            pathInput.error = Translation.tr("Enter an absolute folder path.");
            return;
        }
        checkFolder.project = path;
        checkFolder.running = true;
    }

    Process {
        id: checkFolder
        property string project: ""
        command: ["test", "-d", root.absolutePath(project)]
        onExited: exitCode => {
            if (exitCode !== 0) {
                pathInput.error = Translation.tr("Folder not found.");
                return;
            }
            if (!root.settings.projects.some(path => root.absolutePath(path) === root.absolutePath(project)))
                root.settings.projects = [...root.settings.projects, project];
            pathInput.clear();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        StyledText {
            text: Translation.tr("Projects")
            font.pixelSize: Appearance.font.pixelSize.large
            font.weight: Font.DemiBold
        }

        Row {
            Layout.fillWidth: true
            spacing: 8

            MaterialTextField {
                id: pathInput
                property string error: ""
                width: parent.width - addButton.width - parent.spacing
                placeholderText: "~/dev/…"
                Accessible.name: Translation.tr("Folder path")
                onTextEdited: error = ""
                onAccepted: {
                    if (addButton.enabled)
                        root.addProject();
                }
            }

            IconToolbarButton {
                id: addButton
                width: 40
                height: 40
                y: (pathInput.height - height) / 2
                text: "add"
                Accessible.name: Translation.tr("Add")
                enabled: !checkFolder.running && pathInput.text.trim().length > 0
                onClicked: root.addProject()
                StyledToolTip { text: Translation.tr("Add") }
            }
        }

        StyledText {
            visible: pathInput.error.length > 0
            text: pathInput.error
            color: Appearance.m3colors.m3error
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: root.settings.projects
            ScrollBar.vertical: ScrollBar {}

            delegate: RowLayout {
                id: row
                required property string modelData
                width: ListView.view.width

                RippleButton {
                    id: openButton
                    Layout.fillWidth: true
                    implicitHeight: 54
                    horizontalPadding: 8
                    buttonRadius: Appearance.rounding.normal
                    colBackground: Appearance.colors.colLayer2
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    text: row.modelData.split("/").pop() || "/"
                    onClicked: openFolder.running = true

                    Process {
                        id: openFolder
                        command: ["xdg-open", root.absolutePath(row.modelData)]
                        onExited: exitCode => {
                            if (exitCode === 0)
                                GlobalStates.sidebarLeftOpen = false;
                            else
                                pathInput.error = Translation.tr("Could not open this folder.");
                        }
                    }

                    contentItem: RowLayout {
                        spacing: 10

                        MaterialSymbol {
                            text: "folder_open"
                            iconSize: 22
                            color: Appearance.colors.colPrimary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                text: openButton.text
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: row.modelData
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                color: Appearance.colors.colSubtext
                                font.pixelSize: Appearance.font.pixelSize.smaller
                            }
                        }
                    }
                }

                IconToolbarButton {
                    text: "close"
                    Accessible.name: Translation.tr("Remove favorite")
                    onClicked: root.settings.projects = root.settings.projects.filter(path => path !== row.modelData)
                    StyledToolTip { text: Translation.tr("Remove favorite") }
                }
            }
        }
    }
}
