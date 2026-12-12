#!/bin/bash
# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# Builds TarisOS PC's installer ISO on an x86_64 Arch Linux machine (as root: sudo
# distro/build-image.sh): an archiso image of a small live Arch Linux with the guided installer
# (distro/iso/airootfs/usr/local/bin/taris-install) on tty1, bootable on UEFI (systemd-boot) and
# BIOS (syslinux). The installed system boots with GRUB, which the installer sets up.
#
# The live system installs TarisOS from the internet: it trusts TarisOS's key (added to the image
# here) and knows the [taris] repository's address (substituted in its pacman.conf here). The
# repository must have been built first (distro/build-repo.sh), and the signing key made
# (distro/make-signing-key.sh). Out: out/images/tarisos-pc-x86_64.iso and its .sha256.
set -euo pipefail

[[ $EUID -eq 0 ]] || {
	echo "Run it as root: sudo $0" >&2
	exit 1
}

here=$(cd "$(dirname "$0")" && pwd)
. "$here/config.sh"
keyring=$(cd "$here/../packaging/pkgbuilds/taris-keyring" && pwd)

profile_src=$here/iso
build=$TARIS_OUT/iso
profile=$build/profile
work=$build/work
images=$TARIS_OUT/images
iso=$images/$TARIS_IMAGE_NAME-$TARIS_ARCH.iso

die() {
	echo "build-image: $*" >&2
	exit 1
}

[[ $(uname -m) == "$TARIS_ARCH" ]] || die "this builds $TARIS_ARCH images (this machine is $(uname -m))"
[[ -f $TARIS_OUT/repo/$TARIS_REPO.db.tar.gz ]] || die "no repository: run distro/build-repo.sh first"
[[ -s $keyring/taris.gpg && -s $keyring/taris-trusted ]] || die "no signing key: run distro/make-signing-key.sh first"

# mkarchiso, and the tools the boot loaders' images need (syslinux for BIOS; the FAT tools and
# xorriso for the EFI system partition's image and the ISO)
echo "## Installing the build tools..."
pacman -S --needed --noconfirm archiso syslinux dosfstools mtools squashfs-tools libisoburn >/dev/null

trap 'rm -rf "$profile"' EXIT

echo "## Preparing the profile..."
rm -rf "$build"
mkdir -p "$profile" "$work" "$images"
cp -a "$profile_src/." "$profile/"

# The live system's TarisOS packages (the installer's screen) come from the repository built here
cat >>"$profile/pacman.conf" <<EOF

[taris]
SigLevel = Never
Server = file://$TARIS_OUT/repo
EOF

# Runs a command that downloads something, up to 5 times: servers often reset connections part-way
retry() {
	local try
	for try in 1 2 3 4 5; do
		"$@" && return 0
		((try < 5)) || break
		echo "$1 failed (try $try of 5); trying again in 20 s..." >&2
		sleep 20
	done
	return 1
}

# The live system trusts TarisOS's key through its taris-keyring package (in the repository
# below), as an installed system does: the installer populates its keyring with it.

# The whole install carried on the ISO: TarisOS's repository, and every Arch Linux package the
# installer can need (the target package list, each graphics driver it may add, and os-prober for
# a dual boot). The live system's pacman reads them from the ISO, so installing needs no network;
# the installed system gets the online configuration afterwards.
echo "## Collecting the packages the installer carries..."
offline=$profile/airootfs/usr/share/taris/offline
db=$build/pacman-db
conf=$build/offline-pacman.conf
mkdir -p "$offline/arch" "$offline/taris" "$db"
cp -aL "$TARIS_OUT/repo/." "$offline/taris/"
cat >"$conf" <<EOF
[options]
Architecture = $TARIS_ARCH
SigLevel = Optional TrustAll
[core]
Include = /etc/pacman.d/mirrorlist
[extra]
Include = /etc/pacman.d/mirrorlist
[multilib]
Include = /etc/pacman.d/mirrorlist
[taris]
# Just the packages copied into the ISO here: they're TarisOS's own, and the ISO's pacman
# verifies them with TarisOS's key when it installs them
SigLevel = Never
Server = file://$TARIS_OUT/repo
EOF
mapfile -t target < <(grep -v '^[[:space:]]*\(#\|$\)' "$profile_src/airootfs/usr/share/taris/installer/packages")
retry pacman -Sy --dbpath "$db" --config "$conf" >/dev/null
retry pacman -Sw --noconfirm --dbpath "$db" --config "$conf" --cachedir "$offline/arch" \
	"${target[@]}" os-prober nvidia-open nvidia-utils lib32-nvidia-utils \
	vulkan-radeon lib32-vulkan-radeon vulkan-intel lib32-vulkan-intel vulkan-swrast >/dev/null
# TarisOS's own packages are in its repository already, not twice
for p in "$offline"/taris/*.pkg.tar.*; do
	rm -f "$offline/arch/${p##*/}"
done
(cd "$offline/arch" && repo-add -q offline.db.tar.gz ./*.pkg.tar.zst)
echo "## The offline packages: $(du -sh "$offline" | cut -f1)"

# The installed system's configuration, with the published repository
sed -i "s|@TARIS_REPO_SERVER@|$TARIS_REPO_SERVER|" "$profile/airootfs/usr/share/taris/installer/pacman.conf"
grep -qF "Server = $TARIS_REPO_SERVER" "$profile/airootfs/usr/share/taris/installer/pacman.conf" ||
	die "the installed system's pacman.conf has no repository address"
! grep -qF '@TARIS_REPO_SERVER@' "$profile/airootfs/usr/share/taris/installer/pacman.conf" ||
	die "the installed system's pacman.conf still has the repository placeholder"

echo "## Building the ISO (this takes a while)..."
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(date +%s)}
version=$(date --date="@$SOURCE_DATE_EPOCH" +%Y.%m.%d)
built=$images/$TARIS_IMAGE_NAME-$version-$TARIS_ARCH.iso
rm -f "$built" "$iso" "$iso.sha256"
mkarchiso -v -w "$work" -o "$images" "$profile"
[[ -s $built ]] || die "mkarchiso made no ISO"
mv -f "$built" "$iso"
(cd "$images" && sha256sum "${iso##*/}" >"$TARIS_IMAGE_NAME-$TARIS_ARCH.iso.sha256")

# The live system's packages (name, version, licence) for the sources release's notes
pacman -Qi --dbpath "$work/x86_64/airootfs/var/lib/pacman" |
	awk -F' *: ' '/^Name/ { n = $2 } /^Version/ { v = $2 } /^Licenses/ { print n " " v "  " $2 }' \
	>"$images/$TARIS_IMAGE_NAME-$TARIS_ARCH-packages.txt"

# The build's work directory is big and no longer needed once the ISO is made
rm -rf "$build"

echo "## Done: $iso ($(du -h "$iso" | cut -f1)), $iso.sha256"
