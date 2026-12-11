// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The camera's switch (/usr/lib/taris/camera, from TarisOS's hardware support on Apple Silicon):
// off takes the camera from its driver and keeps the driver from loading until it's switched on
// again. Off needs no password, on asks for one (its polkit rule). Where the helper isn't
// installed, `present` is false and the switch is left out.
Singleton {
    id: root

    property bool present: false
    property bool enabled: true
    readonly property bool busy: setProc.running

    function refresh(): void {
        getProc.running = true;
    }

    function toggle(): void {
        if (busy)
            return;
        setProc.command = ["pkexec", "/usr/lib/taris/camera", enabled ? "off" : "on"];
        setProc.running = true;
    }

    Process {
        id: checkProc

        running: true
        command: ["test", "-x", "/usr/lib/taris/camera"]
        onExited: code => root.present = code === 0 // qmllint disable signal-handler-parameters
    }

    Process {
        id: getProc

        running: root.present
        command: ["/usr/lib/taris/camera", "status"]
        stdout: StdioCollector {
            onStreamFinished: root.enabled = text.trim() !== "off"
        }
    }

    // Read back afterwards: a cancelled password prompt leaves it as it was
    Process {
        id: setProc

        onExited: root.refresh()
    }
}
