#!/usr/bin/env bash
# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# The archiso profile of TarisOS PC's installer image (mkarchiso, from distro/build-image.sh).
# The live system is a small Arch Linux with the installer (airootfs/usr/local/bin/taris-install)
# on tty1; it needs the internet to install TarisOS from the [taris] package repository.
# shellcheck disable=SC2034

iso_name="tarisos-pc"
iso_label="TARISOS_PC"
iso_publisher="TarisOS <https://github.com/TarisOS/tarisOS-PC>"
iso_application="TarisOS PC installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.bash_profile"]="0:0:644"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/lib/taris/installer"]="0:0:755"
  ["/usr/local/bin/taris-install"]="0:0:755"
)
