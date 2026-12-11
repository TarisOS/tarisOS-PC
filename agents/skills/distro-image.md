# The Repository, the ISO and Whole-Install Tests

Read this before working under `distro/`, or on anything that only shows on a fresh install: the
installer, the first-boot setup screen, the greeter and login, disk encryption, factory reset,
snapshots, and what the image ships.

## How it's built

- `distro/config.sh` - where the repository and the image are published, and every package in
  build order.
- `distro/make-signing-key.sh` - once, on the build machine: the key packages are signed with.
- `distro/build-repo.sh [package...]` - builds and signs the packages into `distro/out/repo`
  (installing what a later build needs), fetches and builds the AUR packages it carries (a changed
  AUR PKGBUILD is shown for review first), keeps sources in `distro/out/sources`.
- `sudo distro/build-image.sh` - builds the installer ISO with
  [archiso](https://github.com/archlinux/archiso) from the profile in `distro/iso/`: a small live
  Arch Linux with the guided installer
  (`distro/iso/airootfs/usr/local/bin/taris-install`) on tty1, bootable on UEFI (systemd-boot) and
  BIOS (syslinux). The installer then installs TarisOS from the `[taris]` repository over the
  internet (so the packages must be published first). Out:
  `distro/out/images/tarisos-pc-x86_64.iso` and its `.sha256`.
- Publishing is by hand (the user's call): the packages to the `packages` release of
  `TarisOS/tarisOS-PC`, the ISO as a versioned release of `TarisOS/tarisOS-PC`. Never publish
  anything yourself.

Everything goes into `distro/out/` (git-ignored, big: not `/tmp`).

## The ISO profile

- `distro/iso/profiledef.sh` - the archiso settings: the ISO's name and label, the boot modes, the
  squashfs compression, and the files that need special permissions.
- `distro/iso/packages.x86_64` - what the live system has. The installer needs its tools
  (`arch-install-scripts`, `cryptsetup`, `btrfs-progs`, `dialog`), the network, and the boot
  loaders' files `mkarchiso` copies out.
- `distro/iso/pacman.conf` - the repositories the live system is built from (the build host's).
- `distro/iso/airootfs/` - the live system's files: the installer, its package list
  (`usr/share/taris/installer/packages`), its pacman settings (the installed system's, with
  `[taris]`), the mirrors, the autologin on tty1, and the boot-time initramfs settings.
- `distro/iso/efiboot/`, `distro/iso/syslinux/` - the boot menus.

`build-image.sh` adds TarisOS's key to the live system's keyring files and fills in the `[taris]`
server address in its `pacman.conf` before building: keep those files' placeholders in step.

## The installer

- `distro/iso/airootfs/usr/local/bin/taris-install` runs as root on the live system, in a dialog
  TUI. It erases one disk, or keeps what's on it and installs alongside the system already there
  (the disk's free space, the other system's EFI partition shared), makes the layout the rest of
  TarisOS expects (ESP at `/boot` on UEFI, btrfs `@` and `@home`, optional LUKS2), runs
  `pacstrap -P` with the host's keyring and `pacman.conf`, configures the system in a chroot,
  records `@factory`, and reboots.
- It must stay in step with what the packages expect: `taris-login` (the greeter, encryption,
  autologin), `taris-snapshots` (snapper's config, `@factory`, `.snapshots`), `taris-hardware-pc`
  (GRUB's settings and hooks) and `taris-desktop` (the greeter's look). When one of them changes
  what a fresh system needs, change the installer too.
- Check what it produced when a mistake would only show at boot (the initramfs has the encrypt
  hook, GRUB's menu names the kernel, the factory snapshot exists).

## Testing

There is no disposable machine for TarisOS yet, and this machine is the user's own TarisOS
install. So:

- Package-level changes are tested by building the package and installing it on this machine
  (see [`packaging.md`](packaging.md)).
- Changes to the ISO, to the installer, to the setup screen, greeter, encryption or factory reset
  need a fresh ISO, booted in a virtual machine or on a spare machine and installed from there.
  Say so to the user, with the exact build commands, instead of claiming such a change is tested.
- Never run the encryption, factory reset or setup helpers on this machine to "test" them: they
  change the disk or the accounts for real.
- What can be checked without an install, check: `bash -n` on every script, `luac -p` on the
  greeter's Hyprland config, a `makepkg` of the packages involved, and the parts of a helper that
  only read (`/usr/lib/taris/encrypt status`; `pkexec /usr/lib/taris/factory-reset --check`, which
  needs root to look at the volume and changes nothing).
