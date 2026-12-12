#!/bin/bash
# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# Run by mkarchiso inside the live system's root before the ISO is made: it starts the installer
# (the greeter session on the graphical target), not a console login.
set -e

systemctl enable greetd.service
systemctl set-default graphical.target
# No console login on tty1 (greetd has it), and no systemd-firstboot prompt before the installer
systemctl mask getty@tty1.service systemd-firstboot.service
