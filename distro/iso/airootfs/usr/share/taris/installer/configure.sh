# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

# What the installed TarisOS is configured with, run inside its chroot by the installer
# (arch-chroot … bash -euo pipefail -s < configure.sh), with UEFI, ALONGSIDE, DISK and LUKS in the
# environment. Every program it runs is one of the target's packages.
sed -i 's/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen

grep -q '^127\.0\.1\.1[[:space:]]' /etc/hosts || echo '127.0.1.1 tarisos.localdomain tarisos' >>/etc/hosts

systemctl enable NetworkManager.service systemd-timesyncd.service power-profiles-daemon.service \
    greetd.service bluetooth.service fstrim.timer
systemctl disable systemd-networkd.service systemd-networkd.socket iwd.service sshd.service 2>/dev/null || true
systemctl mask systemd-networkd-wait-online.service systemd-firstboot.service
systemctl set-default graphical.target

# No root password: the setup screen makes the first account, an administrator (sudo, wheel)
passwd -l root || true
pacman-key --populate taris >/dev/null 2>&1 || true

# First boot: the setup screen (until it has made the first account); factory reset can come back
mkdir -p /var/lib/taris /etc/taris
touch /var/lib/taris/setup-pending /etc/taris/factory

# The greeter's look before anyone has logged in: a new account's (the Taris theme, its
# wallpaper). In a PID namespace of its own: applying a theme signals running apps to reload
# theirs, which would reach the installer's.
look=$(mktemp -d)
unshare --pid --fork --mount-proc env -i PATH=/usr/bin HOME="$look" \
    XDG_CONFIG_HOME="$look/.config" XDG_STATE_HOME="$look/.local/state" \
    XDG_DATA_HOME="$look/.local/share" LANG=en_US.UTF-8 \
    /usr/lib/taris/user-defaults >/dev/null 2>&1 || true
mkdir -p /var/lib/taris/greeter/state/taris/wallpaper
[[ -f $look/.local/state/taris/scheme.json ]] &&
    install -m644 "$look/.local/state/taris/scheme.json" /var/lib/taris/greeter/state/taris/scheme.json
echo /usr/share/backgrounds/taris/17.webp >/var/lib/taris/greeter/state/taris/wallpaper/path.txt
rm -rf "$look"
chown -R root:wheel /var/lib/taris/greeter
chmod -R g+w /var/lib/taris/greeter
find /var/lib/taris/greeter -type d -exec chmod 2775 {} +

# Snapshots before every package change (taris-snapshot-*.hook), and the .snapshots subvolume
snapper --no-dbus -c root create-config -t taris /

# The apps from Flathub (the App Store)
if command -v flatpak >/dev/null; then
    flatpak remote-add --system --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1 || true
fi

# The encrypted boot: TarisOS's boot screen and its password prompt
if [[ $LUKS == yes ]] && command -v plymouth-set-default-theme >/dev/null; then
    plymouth-set-default-theme taris
fi

# The initramfs with the settings written before this chroot, and GRUB
# A shared EFI system partition can be small: in a dual boot only the default initramfs is made
# (the fallback is for a disk moved to another machine)
if [[ $ALONGSIDE == yes ]]; then
    sed -i "s/^PRESETS=.*/PRESETS=('default')/" /etc/mkinitcpio.d/linux.preset
    rm -f /boot/initramfs-linux-fallback.img
fi
mkinitcpio -P
if [[ $UEFI == yes ]]; then
    if ! grub-install --target=x86_64-efi --efi-directory=/boot --boot-directory=/boot \
        --bootloader-id=TarisOS --recheck; then
        # The firmware variables aren't writable here: the fallback file still boots
        grub-install --target=x86_64-efi --efi-directory=/boot --boot-directory=/boot \
            --bootloader-id=TarisOS --no-nvram --recheck
    fi
    # The firmware's fallback boot file: TarisOS's when it has the disk, left alone in a dual boot
    # (it's the other system's)
    if [[ $ALONGSIDE == no ]]; then
        mkdir -p /boot/EFI/BOOT
        cp -f /boot/EFI/TarisOS/grubx64.efi /boot/EFI/BOOT/BOOTX64.EFI
    fi
else
    grub-install --target=i386-pc --boot-directory=/boot --recheck "$DISK"
fi
grub-mkconfig -o /boot/grub/grub.cfg

# In a dual boot, GRUB first, so its menu (the other system included) is what starts
if [[ $ALONGSIDE == yes ]]; then
    order=$(efibootmgr | sed -n 's/^BootOrder: //p') || order=
    entry=$(efibootmgr | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\)\*\{0,1\} TarisOS.*/\1/p' | head -1) || entry=
    if [[ -n $entry ]]; then
        new=$entry
        for e in ${order//,/ }; do
            [[ $e == "$entry" ]] || new+=",$e"
        done
        efibootmgr -o "$new" >/dev/null ||
            echo "The boot order couldn't be changed: choose TarisOS in the firmware's boot menu."
    fi
fi
