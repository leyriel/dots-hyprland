pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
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
    property string error: ""
    readonly property var rows: {
        const query = search.text.trim().toLowerCase();
        const pinned = settings.pinnedClipboard.filter(text => text.toLowerCase().includes(query));
        const recent = Cliphist.fuzzyQuery(search.text);
        const result = [];
        if (pinned.length) {
            result.push({heading: Translation.tr("Pinned clipboard items")});
            for (const text of pinned)
                result.push({text: text, pinned: true});
        }
        if (recent.length) {
            result.push({heading: Translation.tr("Recent clipboard items")});
            for (const entry of recent) {
                const text = StringUtils.cleanCliphistEntry(entry);
                result.push({text: text, entry: entry, canPin: !text.startsWith("[[ binary data")});
            }
        }
        return result;
    }

    onVisibleChanged: {
        if (visible)
            Cliphist.refresh();
    }

    Component.onCompleted: Cliphist.refresh()

    Process {
        id: decodePin
        property string entryId: ""
        command: [Cliphist.cliphistBinary, "decode", entryId]
        stdout: StdioCollector { id: decoded }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.error = Translation.tr("Clipboard item is no longer available.");
                return;
            }
            if (decoded.text && !root.settings.pinnedClipboard.includes(decoded.text))
                root.settings.pinnedClipboard = [decoded.text, ...root.settings.pinnedClipboard];
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        StyledText {
            text: Translation.tr("Clipboard")
            font.pixelSize: Appearance.font.pixelSize.large
            font.weight: Font.DemiBold
        }

        MaterialTextField {
            id: search
            Layout.fillWidth: true
            placeholderText: Translation.tr("Search")
            Accessible.name: placeholderText
        }

        StyledText {
            visible: root.error.length > 0
            text: root.error
            color: Appearance.m3colors.m3error
        }

        StyledText {
            visible: root.rows.length === 0
            text: Translation.tr("No clipboard items found.")
            color: Appearance.colors.colSubtext
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            model: root.rows
            ScrollBar.vertical: ScrollBar {}

            delegate: Loader {
                id: row
                required property var modelData
                width: ListView.view.width
                sourceComponent: modelData.heading ? heading : clip

                Component {
                    id: heading
                    StyledText {
                        topPadding: 8
                        bottomPadding: 4
                        text: row.modelData.heading
                        color: Appearance.colors.colSubtext
                        font.weight: Font.Medium
                    }
                }

                Component {
                    id: clip
                    RowLayout {
                        RippleButton {
                            id: copyButton
                            Layout.fillWidth: true
                            implicitHeight: 44
                            horizontalPadding: 8
                            buttonRadius: Appearance.rounding.normal
                            colBackground: Appearance.colors.colLayer2
                            colBackgroundHover: Appearance.colors.colLayer2Hover
                            text: row.modelData.text.replace(/\s+/g, " ").trim()
                            Accessible.name: `${Translation.tr("Copy")}: ${text}`
                            onClicked: {
                                root.error = "";
                                if (row.modelData.pinned)
                                    Quickshell.clipboardText = row.modelData.text;
                                else
                                    Cliphist.copy(row.modelData.entry);
                            }
                            contentItem: RowLayout {
                                spacing: 8

                                MaterialSymbol {
                                    text: row.modelData.canPin === false ? "inventory_2" : "notes"
                                    iconSize: 18
                                    color: Appearance.colors.colSubtext
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: copyButton.text
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        IconToolbarButton {
                            id: pinButton
                            readonly property bool pinned: row.modelData.pinned === true
                            readonly property string label: Translation.tr(pinned ? "Unpin clipboard item" : "Pin clipboard item")
                            visible: pinned || row.modelData.canPin === true
                            enabled: !decodePin.running
                            text: pinned ? "keep_off" : "keep"
                            Accessible.name: label
                            onClicked: {
                                root.error = "";
                                if (pinned) {
                                    root.settings.pinnedClipboard = root.settings.pinnedClipboard.filter(text => text !== row.modelData.text);
                                } else {
                                    decodePin.entryId = row.modelData.entry.split("\t")[0];
                                    decodePin.running = true;
                                }
                            }
                            StyledToolTip { text: pinButton.label }
                        }
                    }
                }
            }
        }
    }
}
