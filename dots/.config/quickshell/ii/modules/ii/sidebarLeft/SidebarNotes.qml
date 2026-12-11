import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ColumnLayout {
    id: root
    spacing: 8

    readonly property var settings: Persistent.states.sidebar.work
    // Helper hors dépôt : il lit le jeton dans ~/.hermes/.env, jamais dans ces dots.
    readonly property string siyuanScript: Directories.home + "/.local/bin/siyuan-note"

    property bool loadingNotebooks: false
    property bool sending: false
    property string statusKind: "idle" // idle | sending | created | exists | error
    property string statusText: ""
    property string documentUrl: ""

    readonly property string noteText: noteArea.text
    readonly property bool canSend: !sending && !loadingNotebooks && selectedNotebookId.length > 0 && noteText.trim().length > 0
    readonly property string selectedNotebookId: {
        if (notebookCombo.currentIndex < 0 || notebookCombo.currentIndex >= notebookModel.count)
            return "";
        return notebookModel.get(notebookCombo.currentIndex).id;
    }
    readonly property color statusColor: {
        if (root.statusKind === "error")
            return Appearance.m3colors.m3error;
        if (root.statusKind === "created" || root.statusKind === "exists")
            return Appearance.colors.colPrimary;
        return Appearance.colors.colSubtext;
    }

    function setStatus(kind, text) {
        root.statusKind = kind;
        root.statusText = text;
        if (kind !== "exists" && kind !== "created")
            root.documentUrl = "";
    }

    function refreshNotebooks() {
        if (root.loadingNotebooks || root.sending)
            return;
        root.loadingNotebooks = true;
        listNotebooksProcess.running = true;
    }

    function syncNotebookSelection() {
        const wanted = root.settings.siyuanNotebook || "";
        for (let i = 0; i < notebookModel.count; ++i) {
            if (notebookModel.get(i).id === wanted) {
                notebookCombo.currentIndex = i;
                return;
            }
        }
        notebookCombo.currentIndex = -1;
    }

    function handleNotebooks(raw) {
        let payload = null;
        try {
            payload = JSON.parse(String(raw).trim());
        } catch (e) {
            payload = null;
        }
        if (!payload || payload.ok !== true) {
            root.setStatus("error", payload && payload.error ? payload.error : Translation.tr("SiYuan unavailable"));
            return;
        }
        notebookModel.clear();
        for (const notebook of payload.notebooks)
            notebookModel.append({ id: notebook.id, name: notebook.name });
        root.syncNotebookSelection();
        if (root.statusKind === "error")
            root.setStatus("idle", "");
    }

    function sendNote() {
        if (root.sending || root.loadingNotebooks)
            return;
        if (!root.selectedNotebookId) {
            root.setStatus("error", Translation.tr("Choose a notebook"));
            return;
        }
        if (!root.noteText.trim()) {
            root.setStatus("error", Translation.tr("The note is empty"));
            return;
        }
        root.sending = true;
        root.setStatus("sending", Translation.tr("Sending to SiYuan…"));
        // Un seul argument : QProcess ne passe pas par un shell, les retours à la
        // ligne et guillemets de la note arrivent intacts.
        sendProcess.command = [
            root.siyuanScript, "send",
            "--notebook", root.selectedNotebookId,
            "--text=" + root.noteText,
        ];
        sendProcess.running = true;
    }

    function handleSendResult(raw) {
        root.sending = false;
        let payload = null;
        try {
            payload = JSON.parse(String(raw).trim());
        } catch (e) {
            payload = null;
        }
        if (!payload) {
            root.setStatus("error", Translation.tr("Unexpected reply from the SiYuan helper"));
            return;
        }
        if (payload.ok !== true) {
            root.setStatus("error", payload.error || Translation.tr("SiYuan unavailable"));
            return;
        }
        const label = payload.title || payload.hpath || "";
        if (payload.status === "exists")
            root.setStatus("exists", Translation.tr("Already sent: %1").arg(label));
        else
            root.setStatus("created", Translation.tr("Note created: %1").arg(label));
        root.documentUrl = typeof payload.url === "string" ? payload.url : "";
    }

    ListModel {
        id: notebookModel
    }

    IpcHandler {
        target: "sidebarNotes"

        function send(): void {
            root.sendNote();
        }
        function refresh(): void {
            root.refreshNotebooks();
        }
        function status(): string {
            return JSON.stringify({
                sending: root.sending,
                kind: root.statusKind,
                text: root.statusText,
                notebooks: notebookModel.count,
                selectedNotebook: root.selectedNotebookId,
            });
        }
    }

    Process {
        id: listNotebooksProcess
        command: [root.siyuanScript, "notebooks"]
        stdout: StdioCollector {
            id: listOutput
            onStreamFinished: root.handleNotebooks(listOutput.text)
        }
        onExited: (exitCode, exitStatus) => {
            root.loadingNotebooks = false;
        }
    }

    Process {
        id: sendProcess
        stdout: StdioCollector {
            id: sendOutput
            onStreamFinished: root.handleSendResult(sendOutput.text)
        }
        onExited: (exitCode, exitStatus) => {
            root.sending = false;
        }
    }

    Component.onCompleted: root.refreshNotebooks()
    onVisibleChanged: {
        if (visible)
            root.refreshNotebooks();
    }

    StyledText {
        Layout.topMargin: 16
        Layout.leftMargin: 16
        text: Translation.tr("Notes")
        font.pixelSize: Appearance.font.pixelSize.large
        font.weight: Font.DemiBold
    }

    ScrollView {
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        MaterialTextArea {
            id: noteArea
            placeholderText: Translation.tr("Write a note…")
            Accessible.name: Translation.tr("Notes")
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            readOnly: root.sending

            Component.onCompleted: text = root.settings.notes

            // A reload of the shared state file must not replace an active edit.
            Connections {
                target: root.settings
                function onNotesChanged() {
                    if (!noteArea.activeFocus && noteArea.text !== root.settings.notes)
                        noteArea.text = root.settings.notes;
                }
            }

            onActiveFocusChanged: {
                if (!activeFocus && text !== root.settings.notes)
                    root.settings.notes = text;
            }

            onTextChanged: {
                if (activeFocus && text !== root.settings.notes)
                    root.settings.notes = text;
                if (root.statusKind === "created" || root.statusKind === "exists")
                    root.setStatus("idle", "");
            }
        }
    }

    ColumnLayout {
        Layout.margins: 16
        Layout.topMargin: 4
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Appearance.colors.colLayer0Border
        }

        StyledText {
            Layout.fillWidth: true
            text: {
                if (root.statusText)
                    return root.statusText;
                if (root.loadingNotebooks)
                    return Translation.tr("Loading notebooks…");
                if (notebookModel.count === 0)
                    return Translation.tr("No open notebooks");
                if (!root.selectedNotebookId)
                    return Translation.tr("Choose a notebook");
                if (!root.noteText.trim())
                    return Translation.tr("Write a note to send it.");
                return Translation.tr("Local draft");
            }
            color: root.statusColor
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
            Accessible.role: Accessible.StaticText
        }

        GridLayout {
            id: actions
            readonly property bool compact: width < sendButton.implicitWidth + refreshButton.implicitWidth + 158
            Layout.fillWidth: true
            Layout.fillHeight: false
            columns: 3
            columnSpacing: 6
            rowSpacing: 6

            StyledComboBox {
                id: notebookCombo
                Layout.row: 0
                Layout.column: 0
                Layout.columnSpan: actions.compact ? 2 : 1
                Layout.minimumWidth: 0
                Layout.preferredWidth: 160
                buttonRadius: Appearance.rounding.normal
                colBackground: Appearance.colors.colLayer2
                colBackgroundHover: Appearance.colors.colLayer2Hover
                colBackgroundActive: Appearance.colors.colLayer2Active
                model: notebookModel
                textRole: "name"
                displayText: currentIndex < 0 ? Translation.tr("Choose a notebook") : currentText
                Accessible.name: Translation.tr("Choose a notebook")
                enabled: notebookModel.count > 0 && !root.sending && !root.loadingNotebooks
                onActivated: (index) => {
                    if (index >= 0 && index < notebookModel.count) {
                        root.settings.siyuanNotebook = notebookModel.get(index).id;
                        root.setStatus("idle", "");
                    }
                }
            }

            IconToolbarButton {
                id: refreshButton
                Layout.row: 0
                Layout.column: actions.compact ? 2 : 1
                implicitWidth: 36
                implicitHeight: 36
                text: "refresh"
                enabled: !root.loadingNotebooks && !root.sending
                Accessible.name: Translation.tr("Refresh notebooks")
                onClicked: root.refreshNotebooks()
                StyledToolTip { text: Translation.tr("Refresh notebooks") }
            }

            DialogButton {
                id: sendButton
                Layout.row: actions.compact ? 1 : 0
                Layout.column: actions.compact ? 0 : 2
                Layout.columnSpan: actions.compact ? 3 : 1
                Layout.fillWidth: actions.compact
                buttonText: root.sending ? Translation.tr("Sending…") : Translation.tr("Send to SiYuan")
                Accessible.name: buttonText
                enabled: root.canSend
                opacity: 1
                buttonRadius: Appearance.rounding.normal
                buttonColor: enabled ? (hovered ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary) : Appearance.colors.colLayer2
                colRipple: Appearance.colors.colPrimaryActive
                colText: enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                onClicked: root.sendNote()
            }
        }

        DialogButton {
            visible: root.documentUrl.length > 0
            buttonText: Translation.tr("Open in SiYuan")
            Accessible.name: buttonText
            colBackground: Appearance.colors.colLayer2
            onClicked: Qt.openUrlExternally(root.documentUrl)
        }
    }
}
