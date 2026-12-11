# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# TarisOS PC's distribution settings, shared by the repository and image builds (sourced)

# The one architecture this tree builds for. The Apple Silicon tree (TarisOS/tarisOS) is aarch64;
# this one is x86_64 only.
TARIS_ARCH=x86_64

# The package repository (pacman's [taris]): a GitHub release's assets. A pacman repository is
# arch-specific, so this must stay separate from the Apple Silicon tree's packages (the same
# tarisOS-PC repository's packages release keeps the source releases clean; it can move to a
# repository of its own later without changing anything else).
TARIS_REPO=taris
TARIS_REPO_SERVER=https://github.com/TarisOS/tarisOS-PC/releases/download/packages

# Where the installer image (the ISO) and its checksum are published: the latest TarisOS PC
# release on the source repository (versioned releases, v1.0.0 and on; not pre-releases, which
# "latest" skips)
TARIS_IMAGE_BASE=https://github.com/TarisOS/tarisOS-PC/releases/latest/download
TARIS_IMAGE_NAME=tarisos-pc

# Built from the AUR into the repository (fetched when the repository is built; a changed
# PKGBUILD is shown for review before it's built)
TARIS_AUR_PACKAGES=(yay vscodium-bin nordvpn-bin lyrebird-proxy tela-icon-theme whitesur-icon-theme
	fluent-icon-theme-git tor-browser-bin chromium-widevine evdi-dkms)

# This repository's own packages, in build order (each needs the ones before it installed to build)
TARIS_PACKAGES=(
	libcava qt6-m3shapes-git ttf-rubik-vf python-materialyoucolor taris-music
	quickshell-taris taris-cli qmltermwidget-taris taris-shell
	taris-keyring taris-hardware-pc taris-desktop taris-login taris-chromium taris-snapshots
	taris-firewall taris-tor taris-thumbnails taris-wallpapers taris-dev taris-ai taris
)

# Where builds go (big: not in /tmp)
TARIS_OUT="${TARIS_OUT:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/out}"
