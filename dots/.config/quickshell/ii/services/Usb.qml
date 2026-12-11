pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Watches removable storage devices (USB drives, external disks and SD cards)
 * through udev and exposes the current list/count to the shell.
 *
 * The list is rebuilt with `lsblk` on every relevant udev event. This avoids
 * double counting partitions and also catches media changes on card readers,
 * where the block device already exists before a card is inserted.
 */
Singleton {
    id: root

    // Device path -> device object
    property var devices: ({})
    readonly property int deviceCount: Object.keys(root.devices).length
    readonly property var deviceList: Object.keys(root.devices).map(path => root.devices[path])

    readonly property bool enabled: Config?.options?.usb?.enable ?? true
    readonly property bool soundEnabled: Config?.options?.usb?.sound ?? true
    readonly property bool notificationEnabled: Config?.options?.usb?.notification ?? true
    readonly property bool indicatorEnabled: Config?.options?.usb?.indicator ?? true

    readonly property string tooltipText: {
        if (root.deviceCount === 0)
            return Translation.tr("No removable storage connected");
        const lines = [Translation.tr("Removable storage devices: %1").arg(root.deviceCount)];
        for (const device of root.deviceList)
            lines.push(`• ${root.shortName(device.name)}`);
        return lines.join("\n");
    }

    property bool initialScanDone: false
    property bool scanPending: false

    Component.onCompleted: {
        if (root.enabled)
            root.startDetection();
    }

    Component.onDestruction: {
        monitor.running = false;
        scanProcess.running = false;
    }

    onEnabledChanged: {
        if (root.enabled)
            root.startDetection();
        else
            root.stopDetection();
    }

    function startDetection() {
        root.stopDetection();
        root.refresh();
    }

    function stopDetection() {
        monitorRestartTimer.stop();
        scanDebounce.stop();
        scanSettleTimer.stop();
        scanRetryTimer.stop();
        if (monitor.running)
            monitor.running = false;
        if (scanProcess.running)
            scanProcess.running = false;
        root.devices = ({});
        root.initialScanDone = false;
        root.scanPending = false;
    }

    function refresh() {
        if (!root.enabled)
            return;
        if (scanProcess.running) {
            root.scanPending = true;
            return;
        }
        root.scanPending = false;
        scanProcess.running = true;
    }

    Timer {
        id: scanDebounce
        interval: 400
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: scanSettleTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (root.enabled)
                root.refresh();
        }
    }

    Timer {
        id: scanRetryTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.enabled)
                root.refresh();
        }
    }

    Timer {
        id: monitorRestartTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (root.enabled && root.initialScanDone)
                monitor.running = true;
        }
    }

    Process {
        id: scanProcess
        command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,TYPE,TRAN,RM,SIZE,MODEL,VENDOR,LABEL"]
        stdout: StdioCollector {
            id: scanCollector
            onStreamFinished: root.handleScan(scanCollector.text)
        }
        onExited: (exitCode, exitStatus) => {
            if (root.scanPending) {
                root.scanPending = false;
                root.refresh();
            }
            if (exitCode !== 0) {
                console.warn(`[Usb] lsblk exited with code ${exitCode}`);
                if (root.enabled)
                    scanRetryTimer.restart();
            }
        }
    }

    Process {
        id: monitor
        // The timeout prevents an orphaned monitor from surviving a shell
        // restart forever. The state is reconciled by a scan on exit.
        command: ["timeout", "--kill-after=2", "15", "udevadm", "monitor", "--udev", "--subsystem-match=block", "--property"]
        stdout: SplitParser {
            onRead: data => root.handleUdevLine(data)
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.enabled || !root.initialScanDone)
                return;
            if (exitCode !== 0 && exitCode !== 124)
                console.warn(`[Usb] udev monitor exited with code ${exitCode}, restarting`);
            // Catch a device that changed during the tiny restart window.
            scanDebounce.restart();
            monitorRestartTimer.interval = exitCode === 124 ? 100 : 3000;
            monitorRestartTimer.restart();
        }
    }

    // Internal udev event parser state
    property string pendingAction: ""
    property var pendingProperties: ({})

    function handleUdevLine(line) {
        // udevadm prints a header line before each event, and a blank line
        // after the event properties. Either one means the current event is
        // complete.
        if (line.length === 0 || line.startsWith("UDEV ")) {
            finishUdevEvent();
            return;
        }

        const separator = line.indexOf("=");
        if (separator === -1)
            return;

        const key = line.slice(0, separator);
        const value = line.slice(separator + 1);

        if (key === "ACTION")
            root.pendingAction = value;
        root.pendingProperties[key] = value;
    }

    function finishUdevEvent() {
        const action = root.pendingAction;
        const properties = root.pendingProperties;
        root.pendingAction = "";
        root.pendingProperties = ({});

        if (!root.enabled || !root.initialScanDone)
            return;
        if (properties.SUBSYSTEM !== "block")
            return;
        if (action !== "add" && action !== "remove" && action !== "change")
            return;
        // Partitions cause useless rescans; whole disks are what we count.
        // Remove events may omit DEVTYPE, so only filter when it is present.
        if (properties.DEVTYPE !== undefined && properties.DEVTYPE !== "disk")
            return;

        scanDebounce.restart();
        // A second, later scan catches slow media initialisation (card readers)
        // where the first scan may still see a zero-sized disk.
        scanSettleTimer.restart();
    }

    function handleScan(rawText) {
        if (!root.enabled)
            return;

        let parsed;
        try {
            parsed = JSON.parse(rawText);
        } catch (e) {
            console.warn("[Usb] Failed to parse lsblk output:", e);
            scanRetryTimer.restart();
            return;
        }

        const previous = root.devices;
        const next = {};
        for (const device of (parsed?.blockdevices ?? [])) {
            if (!root.isRemovableStorage(device))
                continue;
            const path = device.path || `/dev/${device.name}`;
            next[path] = {
                path: path,
                name: root.friendlyName(device),
                label: (device.label || "").trim(),
                size: Number(device.size) || 0,
                transport: device.tran || "",
            };
        }

        const wasInitialized = root.initialScanDone;
        root.devices = next;
        root.initialScanDone = true;

        if (!wasInitialized) {
            // First inventory after startup or after re-enabling detection:
            // silently adopt the devices that are already connected.
            monitor.running = true;
            return;
        }

        const added = Object.keys(next).filter(path => !previous[path]);
        const removed = Object.keys(previous).filter(path => !next[path]);

        for (const path of added)
            root.announce(true, next[path].name);
        for (const path of removed)
            root.announce(false, previous[path].name);
    }

    function isRemovableStorage(device) {
        if (device.type !== "disk")
            return false;
        if (!(Number(device.size) > 0))
            return false;
        const transport = (device.tran || "").toLowerCase();
        // USB keys, external SSDs/HDDs and USB card readers.
        if (transport === "usb")
            return true;
        // SD cards and other removable media exposed as a disk.
        return device.rm === true;
    }

    function shortName(name) {
        return name.length > 48 ? `${name.slice(0, 47)}…` : name;
    }

    function friendlyName(device) {
        const vendor = (device.vendor || "").trim();
        const model = (device.model || "").trim();
        const label = (device.label || "").trim();
        let name = model;

        if (!name || /^massstorageclass$/i.test(name))
            name = label || vendor || device.name || Translation.tr("Removable storage");
        else if (vendor && !name.toLowerCase().includes(vendor.toLowerCase()))
            name = `${vendor} ${name}`;

        if (label && !name.toLowerCase().includes(label.toLowerCase()))
            name = `${name} (${label})`;

        return name;
    }

    function announce(isAdd, deviceName) {
        if (root.soundEnabled)
            Audio.playSystemSound(isAdd ? "device-added" : "device-removed");

        if (root.notificationEnabled) {
            const title = isAdd
                ? Translation.tr("Removable storage connected")
                : Translation.tr("Removable storage disconnected");
            Quickshell.execDetached([
                "notify-send",
                title,
                deviceName,
                "-a", "Shell",
                "--hint=int:transient:1",
            ]);
        }
    }
}
