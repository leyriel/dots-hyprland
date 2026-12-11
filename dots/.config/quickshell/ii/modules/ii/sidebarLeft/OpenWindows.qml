pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

ScrollView {
    id: root
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    readonly property var groups: {
        const byWorkspace = new Map();
        const pinned = [];
        for (const window of HyprlandData.windowList) {
            if (!window.mapped || window.hidden)
                continue;
            if (window.class === "herdr-app" || window.initialClass === "herdr-app") {
                pinned.push(window);
                continue;
            }
            const workspace = window.workspace;
            if (!byWorkspace.has(workspace.id))
                byWorkspace.set(workspace.id, {id: workspace.id, label: workspace.name, windows: []});
            byWorkspace.get(workspace.id).windows.push(window);
        }
        const workspaces = Array.from(byWorkspace.values()).sort((a, b) => a.id - b.id);
        return pinned.length ? [{label: "Herdr", pinned: true, windows: pinned}, ...workspaces] : workspaces;
    }

    ColumnLayout {
        width: root.availableWidth
        spacing: 6

        StyledText {
            Layout.topMargin: 16
            Layout.leftMargin: 16
            Layout.bottomMargin: 6
            text: Translation.tr("Workspaces")
            font.pixelSize: Appearance.font.pixelSize.large
            font.weight: Font.DemiBold
        }

        StyledText {
            visible: root.groups.length === 0
            Layout.margins: 12
            text: Translation.tr("No open windows")
            color: Appearance.colors.colSubtext
        }

        Repeater {
            model: root.groups
            delegate: ColumnLayout {
                id: group
                required property var modelData
                Layout.fillWidth: true
                Layout.margins: 10
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6

                    MaterialSymbol {
                        visible: group.modelData.pinned === true
                        text: "keep"
                        iconSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colSubtext
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: group.modelData.pinned ? group.modelData.label :
                            `${Translation.tr("Workspace")} ${group.modelData.label}`
                        elide: Text.ElideRight
                        color: Appearance.colors.colSubtext
                        font.weight: Font.Medium
                    }

                    StyledText {
                        visible: !group.modelData.pinned && group.modelData.id === HyprlandData.activeWorkspace?.id
                        text: Translation.tr("Active")
                        color: Appearance.colors.colPrimary
                        font.pixelSize: Appearance.font.pixelSize.smaller
                    }
                }

                Repeater {
                    model: group.modelData.windows
                    delegate: RippleButton {
                        id: windowButton
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 48
                        horizontalPadding: 8
                        buttonRadius: Appearance.rounding.normal
                        colBackground: Appearance.colors.colLayer2
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        text: modelData.title || modelData.class
                        Accessible.name: text
                        onClicked: {
                            const address = modelData.address;
                            GlobalStates.sidebarLeftOpen = false;
                            Qt.callLater(() => Hyprland.dispatch(`focuswindow address:${address}`));
                        }

                        contentItem: RowLayout {
                            spacing: 10

                            Image {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                source: Quickshell.iconPath(AppSearch.guessIcon(windowButton.modelData.class), "image-missing")
                                fillMode: Image.PreserveAspectFit
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: windowButton.text
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: group.modelData.pinned === true
                                implicitWidth: workspaceLabel.implicitWidth + 14
                                implicitHeight: 24
                                radius: height / 2
                                color: Appearance.colors.colLayer3

                                StyledText {
                                    id: workspaceLabel
                                    anchors.centerIn: parent
                                    text: windowButton.modelData.workspace.name
                                    color: Appearance.colors.colSubtext
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                }
                            }
                        }

                        StyledToolTip {
                            text: windowButton.text
                        }
                    }
                }
            }
        }
    }
}
