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

# The live system trusts TarisOS's key (the installer populates its keyring with it), and its
# pacman knows where the repository is. pacstrap copies both into the installed system.
install -d "$profile/airootfs/usr/share/pacman/keyrings"
install -m644 "$keyring/taris.gpg" "$keyring/taris-trusted" "$keyring/taris-revoked" \
	"$profile/airootfs/usr/share/pacman/keyrings/"
sed -i "s|@TARIS_REPO_SERVER@|$TARIS_REPO_SERVER|" "$profile/airootfs/etc/pacman.conf"
grep -qF "Server = $TARIS_REPO_SERVER" "$profile/airootfs/etc/pacman.conf" ||
	die "the live system's pacman.conf has no repository address"
! grep -qF '@TARIS_REPO_SERVER@' "$profile/airootfs/etc/pacman.conf" ||
	die "the live system's pacman.conf still has the repository placeholder"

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
