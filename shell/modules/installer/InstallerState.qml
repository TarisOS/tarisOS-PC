// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// The installer's choices and its work: /usr/lib/taris/installer (as root, through pkexec) lists
// the disks and installs.
Scope {
    id: root

    enum Step {
        Welcome,
        Disk,
        Partition,
        Encryption,
        Confirm,
        Installing,
        Done
    }

    property int step: InstallerState.Welcome

    // The disks, as the engine listed them
    property list<var> disks: []
    property string disk: ""
    property bool uefi: false

    readonly property var diskInfo: {
        for (const d of disks)
            if (d.name === disk)
                return d;
        return null;
    }

    readonly property var partitions: diskInfo ? diskInfo.partitions : []
    readonly property var freeRegions: diskInfo ? diskInfo.free : []
    readonly property real biggestFree: freeRegions.reduce((biggest, region) => Math.max(biggest, region.size), 0)

    // Partitioning: automatic (erase the disk, or use its free space) or manual
    property bool manual: false
    property bool alongside: false
    property string rootPart: ""
    property string espPart: ""
    property var createRegion: null

    // Encryption
    property bool encrypt: false
    property string password: ""
    property string passwordAgain: ""

    // The installation
    property int progress: 0
    property string message: ""
    property string error: ""

    readonly property bool working: installProc.running || listProc.running
    readonly property bool passwordReady: password.length > 0 && password === passwordAgain

    function refresh(): void {
        listProc.running = true;
    }

    function install(): void {
        if (working)
            return;
        error = "";
        progress = 0;
        message = "";
        step = InstallerState.Installing;
        installProc.stdinEnabled = true;
        installProc.running = true;
    }

    function restart(): void {
        rebootProc.running = true;
    }

    // Another disk: the partitions chosen on the last one are gone (the EFI one starts at the
    // disk's own)
    onDiskChanged: {
        rootPart = "";
        createRegion = null;
        espPart = diskInfo ? (diskInfo.esp ?? "") : "";
    }

    Component.onCompleted: refresh()

    Process {
        id: listProc

        command: ["pkexec", "/usr/lib/taris/installer"]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify({
                cmd: "list"
            }) + "\n");
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data.error)
                        root.error = data.error;
                    if (data.uefi !== undefined)
                        root.uefi = data.uefi;
                    if (!data.disks)
                        return;
                    root.disks = data.disks;
                    if (!root.disk && data.disks.length > 0)
                        root.disk = data.disks[0].name;
                } catch (e) {
                }
            }
        }
        onExited: code => { // qmllint disable signal-handler-parameters
            if (code !== 0 && root.disks.length === 0 && root.error === "")
                root.error = "The disks couldn't be read";
        }
    }

    Process {
        id: installProc

        command: ["pkexec", "/usr/lib/taris/installer"]
        stdinEnabled: true
        onStarted: {
            const request = {
                cmd: "install",
                disk: root.disk,
                mode: root.manual ? "manual" : (root.alongside ? "alongside" : "erase"),
                root: root.rootPart,
                esp: root.espPart,
                encrypt: root.encrypt,
                password: root.password
            };
            if (root.manual && root.createRegion)
                request.create = root.createRegion;
            write(JSON.stringify(request) + "\n");
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data.progress !== undefined) {
                        root.progress = data.progress;
                        root.message = data.message ?? "";
                    }
                    if (data.error)
                        root.error = data.error;
                    if (data.done) {
                        root.step = InstallerState.Done;
                        root.password = "";
                        root.passwordAgain = "";
                    }
                } catch (e) {
                }
            }
        }
        onExited: code => { // qmllint disable signal-handler-parameters
            if (code !== 0 && !root.error)
                root.error = "The installation failed (see the log on this console: Ctrl+Alt+F2)";
        }
    }

    Process {
        id: rebootProc

        // As root, like the installation (the greeter's user can't reboot the machine)
        command: ["pkexec", "/usr/lib/taris/installer"]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify({
                cmd: "reboot"
            }) + "\n");
            stdinEnabled = false;
        }
    }
}
