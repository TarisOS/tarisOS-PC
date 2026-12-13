// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Spatial audio's switch: WirePlumber's taris.spatial-audio setting (taris-hardware-pc's
// spatial-audio.lua), saved across restarts. The analog jack has a setting of its own, off by
// default: what is plugged into it may be a soundbar, which the virtual speakers make worse, and
// only the user knows when it is headphones.
Singleton {
    id: root

    // The selected output is the analog jack: its name is the only thing that says so
    readonly property bool onJack: (Audio.sink?.name ?? "").includes("Headphones")
    readonly property string setting: onJack ? "taris.spatial-audio-jack" : "taris.spatial-audio"
    property bool available: false
    property bool enabled: true
    readonly property bool busy: setProc.running

    function refresh(): void {
        getProc.running = false;
        getProc.command = ["wpctl", "settings", root.setting];
        getProc.running = true;
    }

    function toggle(): void {
        if (busy || !available)
            return;
        setProc.command = ["wpctl", "settings", "--save", root.setting, enabled ? "false" : "true"];
        setProc.running = true;
    }

    onSettingChanged: refresh()

    // "Value: true (Saved: true)", or "Setting '...' not found" without the setting
    Process {
        id: getProc

        command: ["wpctl", "settings", root.setting]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = text.match(/^Value: (true|false)/);
                root.available = !!value;
                if (value)
                    root.enabled = value[1] === "true";
            }
        }
    }

    Process {
        id: setProc

        onExited: root.refresh()
    }
}
