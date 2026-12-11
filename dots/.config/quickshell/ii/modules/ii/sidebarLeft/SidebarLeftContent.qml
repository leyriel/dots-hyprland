import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Qt.labs.synchronizer

Item {
    id: root
    required property var scopeRoot
    property int sidebarPadding: 10
    anchors.fill: parent
    property bool aiChatEnabled: Config.options.policies.ai !== 0
    property bool translatorEnabled: Config.options.sidebar.translator.enable
    property bool animeEnabled: Config.options.policies.weeb !== 0
    property bool animeCloset: Config.options.policies.weeb === 2
    property var tabButtonList: [
        {"icon": "workspaces", "name": Translation.tr("Windows")},
        {"icon": "folder", "name": Translation.tr("Projects")},
        {"icon": "edit_note", "name": Translation.tr("Notes")},
        {"icon": "content_paste", "name": Translation.tr("Clipboard")},
        ...(root.aiChatEnabled ? [{"icon": "neurology", "name": Translation.tr("Intelligence")}] : []),
        ...(root.translatorEnabled ? [{"icon": "translate", "name": Translation.tr("Translator")}] : []),
        ...((root.animeEnabled && !root.animeCloset) ? [{"icon": "bookmark_heart", "name": Translation.tr("Anime")}] : [])
    ]
    property int tabCount: swipeView.count

    function focusActiveItem() {
        swipeView.currentItem.forceActiveFocus()
    }

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier) {
            if (event.key === Qt.Key_PageDown) {
                swipeView.incrementCurrentIndex()
                event.accepted = true;
            }
            else if (event.key === Qt.Key_PageUp) {
                swipeView.decrementCurrentIndex()
                event.accepted = true;
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: sidebarPadding
        }
        spacing: sidebarPadding

        ToolbarTabBar {
            id: tabBar
            Layout.fillWidth: true
            implicitHeight: 50
            tabButtonList: root.tabButtonList
            currentIndex: swipeView.currentIndex

            delegate: ToolbarTabButton {
                id: tab
                required property int index
                required property var modelData
                current: index === tabBar.currentIndex
                materialSymbol: modelData.icon
                implicitWidth: Math.min(96, (root.width - 2 * root.sidebarPadding + 4) / root.tabButtonList.length - 4)
                implicitHeight: 48
                horizontalPadding: 2
                verticalPadding: 4
                buttonRadius: Appearance.rounding.normal
                Accessible.name: modelData.name
                onClicked: tabBar.setCurrentIndex(index)

                contentItem: ColumnLayout {
                    spacing: 2
                    MaterialSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        iconSize: 20
                        text: tab.materialSymbol
                        color: tab.current ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colSubtext
                    }
                    StyledText {
                        id: tabLabel
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        font.pixelSize: Math.min(11, Appearance.font.pixelSize.smaller)
                        text: tab.modelData.name
                        color: tab.current ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colSubtext
                    }
                }

                StyledToolTip {
                    extraVisibleCondition: tabLabel.truncated
                    text: tab.modelData.name
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: swipeView.implicitWidth
            implicitHeight: swipeView.implicitHeight
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            SwipeView { // Content pages
                id: swipeView
                anchors.fill: parent
                anchors.margins: 1
                spacing: 10
                currentIndex: tabBar.currentIndex

                clip: true
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: swipeView.width
                        height: swipeView.height
                        radius: Appearance.rounding.small
                    }
                }

                contentChildren: [
                    windows.createObject(),
                    projects.createObject(),
                    notes.createObject(),
                    clipboard.createObject(),
                    ...(root.aiChatEnabled ? [aiChat.createObject()] : []),
                    ...(root.translatorEnabled ? [translator.createObject()] : []),
                    ...(root.animeEnabled ? [anime.createObject()] : []),
                ]
            }
        }

        Component {
            id: windows
            OpenWindows {}
        }
        Component {
            id: projects
            FavoriteProjects {}
        }
        Component {
            id: notes
            SidebarNotes {}
        }
        Component {
            id: clipboard
            SidebarClipboard {}
        }
        Component {
            id: aiChat
            AiChat {}
        }
        Component {
            id: translator
            Translator {}
        }
        Component {
            id: anime
            Anime {}
        }
    }
}
