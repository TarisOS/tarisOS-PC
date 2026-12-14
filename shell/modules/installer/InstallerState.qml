// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// The installer's choices and its work: /usr/lib/taris/installer (as root, through pkexec) lists
// the disks, changes their partitions, and installs.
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
    // The machine's memory, and the swap hibernation needs (the engine works them out)
    property real memory: 0
    property real swapSize: 0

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

    // Manual: which partition is used for a role. Deleting, resizing and creating are done on
    // the disk as they are asked for (see confirmDelete and the others), never saved for the
    // installation, so what the list shows is always what is really there.
    property string manualSelected: ""
    property string pendingDelete: "" // The partition the delete dialog is asking about
    property var pendingCreate: null // The partition being made, shown until the list is read again
    property string partitionError: ""
    property var manualUse: ({
        root: "",
        esp: "",
        home: "",
        swap: ""
    })
    property var manualFormats: ({
        root: "btrfs",
        esp: "",
        home: "",
        swap: "swap"
    })

    readonly property bool manualReady: {
        const has = name => partitions.some(p => p.name === name);
        if (!(manualUse.root !== "" && has(manualUse.root) && (!uefi || (manualUse.esp !== "" && has(manualUse.esp)))))
            return false;
        if (hibernate) {
            const swapPart = partitions.find(p => p.name === manualUse.swap);
            if (!swapPart || swapPart.size < swapSize)
                return false;
        }
        return true;
    }

    // Hibernation: a swap partition made for it, or the swap assigned in manual mode
    property bool hibernate: false

    // Encryption
    property bool encrypt: false
    property string password: ""
    property string passwordAgain: ""

    // The installation
    property int progress: 0
    property string message: ""
    property string error: ""

    // The partition changes run one at a time, each as one pkexec of the engine
    property var opQueue: []

    readonly property var currentOp: partProc.request
    readonly property bool busy: partProc.running

    readonly property bool working: installProc.running || listProc.running || partProc.running
    readonly property bool passwordReady: password.length > 0 && password === passwordAgain

    function refresh(): void {
        // A change in progress refreshes the list when it finishes
        if (partProc.running)
            return;
        // The last run closed stdin: each run needs it open again for the request
        listProc.stdinEnabled = true;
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

    // Drop what the fresh list no longer has: a partition deleted, a free region taken
    function prune(): void {
        const names = partitions.map(p => p.name);
        if (manualSelected.startsWith("free:")) {
            const start = Number(manualSelected.slice(5));
            if (!freeRegions.some(f => f.start === start))
                manualSelected = "";
        } else if (manualSelected !== "" && !names.includes(manualSelected)) {
            manualSelected = "";
        }
        if (pendingDelete !== "" && !names.includes(pendingDelete))
            pendingDelete = "";
        const use = Object.assign({}, manualUse);
        let changed = false;
        for (const role in use)
            if (use[role] !== "" && !names.includes(use[role])) {
                use[role] = "";
                changed = true;
            }
        if (changed)
            manualUse = use;
    }

    function forget(part: string): void {
        const use = Object.assign({}, manualUse);
        for (const role in use)
            if (use[role] === part)
                use[role] = "";
        manualUse = use;
        if (manualSelected === part)
            manualSelected = "";
        if (pendingDelete === part)
            pendingDelete = "";
    }

    function roleOf(part: string): string {
        return Object.keys(manualUse).find(role => manualUse[role] === part) ?? "";
    }

    function assign(role: string, part: string, format: string): void {
        const use = Object.assign({}, manualUse);
        for (const r in use)
            if (use[r] === part)
                use[r] = "";
        use[role] = part;
        manualUse = use;
        manualFormats = Object.assign({}, manualFormats, {
            [role]: format
        });
    }

    function unassign(role: string): void {
        manualUse = Object.assign({}, manualUse, {
            [role]: ""
        });
    }

    // The first click asks, the second deletes: a partition is gone at once, not at install
    function askDelete(part: string): void {
        pendingDelete = part;
    }

    function cancelDelete(): void {
        pendingDelete = "";
    }

    function confirmDelete(): void {
        const part = pendingDelete;
        pendingDelete = "";
        enqueue({
            req: {
                cmd: "partition",
                disk,
                op: "delete",
                part
            },
            kind: "delete",
            part
        });
    }

    function resizePartition(part: string, size: real): void {
        enqueue({
            req: {
                cmd: "partition",
                disk,
                op: "resize",
                part,
                size
            }
        });
    }

    // A new partition at the start of the free region, of the given size in GB (the whole
    // region when it is 0 or unreadable)
    function createPartition(role: string, region: var, gb: real): void {
        const available = region.end - region.start;
        const wanted = gb > 0 ? Math.round(gb * 1024 * 1024 * 1024) : available;
        const size = Math.max(64 * 1024 * 1024, Math.min(wanted, available));
        pendingCreate = {
            start: region.start,
            role,
            size
        };
        enqueue({
            req: {
                cmd: "partition",
                disk,
                op: "create",
                role,
                start: region.start,
                end: region.start + size
            },
            role,
            format: role === "esp" ? "fat32" : role === "swap" ? "swap" : "btrfs"
        });
        // The region is about to change: nothing selected until the list is read again
        manualSelected = "";
    }

    function enqueue(op: var): void {
        partitionError = "";
        opQueue = opQueue.concat([op]);
        if (!partProc.running)
            startNext();
    }

    function startNext(): void {
        if (partProc.running || opQueue.length === 0)
            return;
        partProc.request = opQueue[0];
        opQueue = opQueue.slice(1);
        // The last run closed stdin: each run needs it open again for the request
        partProc.stdinEnabled = true;
        partProc.running = true;
    }

    // Another disk: the choices made on the last one are gone
    onDiskChanged: {
        manualSelected = "";
        pendingDelete = "";
        pendingCreate = null;
        partitionError = "";
        manualUse = ({
            root: "",
            esp: "",
            home: "",
            swap: ""
        });
        manualFormats = ({
            root: "btrfs",
            esp: "",
            home: "",
            swap: "swap"
        });
    }

    // Entering the partitioning step: the disk may have changed since it was last listed
    onStepChanged: {
        if (step === InstallerState.Partition)
            refresh();
    }

    // Switching between automatic and manual: same, so the free space shown is the real one
    onManualChanged: refresh()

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
                    if (data.memory !== undefined)
                        root.memory = data.memory;
                    if (data.swap !== undefined)
                        root.swapSize = data.swap;
                    if (!data.disks)
                        return;
                    root.disks = data.disks;
                    if (!root.disk && data.disks.length > 0)
                        root.disk = data.disks[0].name;
                    root.prune();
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
        id: partProc

        property var request: null
        property string made: ""

        command: ["pkexec", "/usr/lib/taris/installer"]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify(request.req) + "\n");
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data.error)
                        root.partitionError = data.error;
                    if (data.part)
                        partProc.made = data.part;
                } catch (e) {
                }
            }
        }
        onExited: code => { // qmllint disable signal-handler-parameters
            const done = partProc.request;
            partProc.request = null;
            root.pendingCreate = null;
            if (code === 0 && done) {
                if (done.role && partProc.made !== "")
                    root.assign(done.role, partProc.made, done.format);
                if (done.kind === "delete")
                    root.forget(done.part);
            } else if (root.partitionError === "") {
                root.partitionError = "The disk couldn't be changed";
            }
            partProc.made = "";
            if (root.opQueue.length > 0)
                root.startNext();
            else
                root.refresh();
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
                encrypt: root.encrypt,
                password: root.password,
                hibernate: root.hibernate
            };
            if (root.manual) {
                const manual = {
                    root: {
                        part: root.manualUse.root,
                        format: "btrfs"
                    }
                };
                for (const role of ["esp", "home", "swap"])
                    if (root.manualUse[role])
                        manual[role] = {
                            part: root.manualUse[role],
                            format: root.manualFormats[role]
                        };
                request.manual = manual;
            }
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
