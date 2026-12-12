// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded

// The installer of TarisOS PC's live image (taris-qs -p installer.qml, run by greetd instead of
// the greeter when the ISO starts): disks, partitioning, encryption, installation.

import "modules"
import "modules/installer"
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id: root

    settings.watchFiles: false

    GSFLoader {}

    InstallerState {
        id: installerState
    }

    WlSessionLock {
        id: lock

        locked: true

        WlSessionLockSurface {
            id: surface

            color: "black"

            InstallerScreen {
                anchors.fill: parent
                screen: surface.screen
                installer: installerState
                visible: surface.screen === Quickshell.screens[0]
            }
        }
    }
}
