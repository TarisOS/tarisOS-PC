# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# The live system's root shell on tty1 is the installer, not a shell (TARIS_INSTALLER_DONE lets
# the installer leave a shell when it has finished or been cancelled).
if [ -z "${TARIS_INSTALLER_DONE:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
    export TARIS_INSTALLER_DONE=1
    exec /usr/local/bin/taris-install
fi
