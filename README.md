<p align="center">
<img src="shell/assets/logo.png" alt="TarisOS logo" width="160">
</p>

<h1 align="center">TarisOS</h1>

<p align="center">
A minimal, fast, low-power desktop for x86_64 PCs.
</p>

<p align="center">
<a href="#installation">Installation</a> ·
<a href="#features">Features</a> ·
<a href="#using-tarisos">Using TarisOS</a> ·
<a href="#getting-help">Getting help</a> ·
<a href="#building-tarisos">Building</a> ·
<a href="#license">License</a>
</p>

---



https://github.com/user-attachments/assets/614bc088-618d-4fd8-a2dd-5f6aca37c02a



TarisOS is a Linux desktop for x86_64 PCs. It's built on [Arch Linux](https://archlinux.org), uses
[Hyprland](https://hypr.land) for windows, and comes with its own desktop shell, Taris.

It starts as a finished desktop, ready to use. Nothing runs unless it has to, so the computer stays
quiet and cool, and the battery lasts.

The Apple Silicon version is a separate project, in
[TarisOS/tarisOS](https://github.com/TarisOS/tarisOS).

> [!NOTE]
> Please back up anything important on your computer before installing: the installer either
> erases the disk you choose or changes its partition table to make room for TarisOS.

## Contents

- [Installation](#installation)
- [Features](#features)
- [Supported PCs](#supported-pcs)
- [Using TarisOS](#using-tarisos)
- [Configuration](#configuration)
- [Removing TarisOS](#removing-tarisos)
- [Getting help](#getting-help)
- [Building TarisOS](#building-tarisos)
- [Contributing](#contributing)
- [Repository layout](#repository-layout)
- [Credits](#credits)
- [License](#license)

## Installation

Before you start, you'll need:

- a 64-bit x86 PC (Intel or AMD), with UEFI or BIOS, and Secure Boot turned off
- a USB stick (2 GB or more) to write the installer to
- a disk to install TarisOS on: the installer erases the whole disk you choose, so it isn't a
  dual-boot install
- an internet connection (the installer downloads TarisOS while it installs)
- a backup of anything important

**1. Download the installer.** Get `tarisos-pc-x86_64.iso` (and its `.sha256` file, to check it)
from the [latest release](https://github.com/TarisOS/tarisOS-PC/releases/latest).

**2. Write it to the USB stick.** On Linux, `dd` does it (check the stick's device with `lsblk`
first: everything on it is erased):

```sh
sudo dd if=tarisos-pc-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

On Windows or macOS, any ISO writer works (balenaEtcher, Rufus, Ventoy).

**3. Start the installer.** Plug the stick in and boot from it (usually with a key pressed at
startup: see your PC's manual, or its boot menu key). Secure Boot must be off in the firmware's
settings. The installer starts on its own.

**4. Choose what to do.** The installer asks for the disk to install on, and whether to erase it or
install alongside the system already on it (Windows, for example). Then it asks whether to
encrypt the disk, and installs TarisOS: it makes the partitions, downloads and installs the
system, and sets up the boot loader. It takes 10 to 30 minutes, depending on the connection and
the disk. It needs an internet connection first: if there isn't one, it offers Wi-Fi and ethernet
setup.

**5. Restart.** When it's done, remove the stick and restart. The first start shows the setup
screen: it asks for your account, time zone and keyboard, and then you're on your new desktop.

## Features

### The desktop

The Taris shell gives you a bar, a dock, an app launcher and drawer, notifications, a dashboard,
a window overview and a lock screen, built with [Quickshell](https://quickshell.outfoxxed.me).

The Settings app (<kbd>SUPER</kbd> + <kbd>,</kbd>) covers almost everything, from network and
displays to colours, security, backups and updates, and its search finds individual options.

The App Store brings Arch Linux's repositories, Flathub, the AUR and TarisOS's own repository into
one place. You can also install from the launcher by typing `>install`.

Colours come from TarisOS's own theme, any of the bundled schemes, or your wallpaper, and you can
tweak them and save your own themes.

Coding agents get a terminal in the dashboard and a workspace of their own (<kbd>SUPER</kbd> +
<kbd>A</kbd>). OpenCode is the default, installed in the background at first boot, and agents get
instructions about the system so they know where things live and what not to touch.

### The system

You log in once, on a screen that looks like the lock screen. With disk encryption on, your disk
password is your login, so it's still the only password you type. Encryption can be turned on at
any time from Settings > Security.

Settings > Backup & restore backs up the whole system, everyone's files included, on demand or on
a schedule, and can restore any backup or reset TarisOS to how it was installed. A snapshot is also
taken before every package change.

Settings > General > Updates updates everything at once, from the system to AUR and Flatpak apps.

The firewall lets nothing in unless your PC asked for it, and an account locks for ten minutes
after ten wrong passwords.

### PC hardware

TarisOS PC supports what x86_64 machines are made of:

- Intel and AMD processors, with their microcode updated
- Intel, AMD and NVIDIA graphics (the installer adds the NVIDIA driver when it finds an NVIDIA
  card; it's `nvidia-open`, for Turing and newer, so older cards install `nvidia` by hand)
- Wi-Fi, ethernet and Bluetooth
- Sound through PipeWire, with Intel's DSP firmware
- Battery charge limits and power profiles on laptops
- External displays, with each monitor remembering its settings
- zram swap, so the disk isn't used for swapping

### Apps

| | |
| --- | --- |
| Browser | Chromium, with Google sign-in and sync, and streaming video |
| Private browsing | Tor Browser |
| Terminal | kitty |
| Files | Nautilus |
| Text | GNOME Text Editor, Neovim |
| Code | VSCodium |
| Music | Taris Music, a YouTube Music player without the ads |
| Images, video, PDFs | imv, mpv, VLC, Evince |
| Disks | GNOME Disks |
| Phone | KDE Connect |
| Torrents | qBittorrent |
| Screenshots | The shell's own tool, with swappy for editing |
| Privacy | Tor for the whole system, from the taskbar; NordVPN |
| GitHub | GitHub CLI |

VSCodium, Steam, OBS Studio, LibreOffice, Firefox and NordVPN are in the launcher and download the
first time you open them. Chinese, Japanese and Korean input installs when you turn it on in
Settings > Keyboard.

## Supported PCs

TarisOS runs on 64-bit x86 computers: Intel or AMD CPUs, Intel, AMD or NVIDIA graphics, and either
UEFI or BIOS (UEFI is what it's normally installed with). It's a general PC system, so there's no
list of models: if the computer can run Arch Linux, TarisOS should run on it too.

A few things are worth knowing before you install:

- **Secure Boot** must be off: TarisOS's boot loader isn't signed for it.
- **Erasing or keeping the other system.** The installer can erase the whole disk, or install
  alongside what's on it (UEFI only): TarisOS goes in the disk's free space, sharing the EFI
  system partition, and GRUB offers both systems at start. Free space has to be there first:
  shrink a partition from the other system (Windows Disk Management: right-click the Start
  button, Disk Management, right-click the partition, Shrink Volume). Shut the other system
  down fully (no Fast Startup, no hibernation).
- **BitLocker:** if the other system's disk is encrypted with it, keep the recovery key at hand -
  changing the boot entry can make it ask for it once.
- **NVIDIA graphics** get `nvidia-open` from the installer, which is for Turing (GTX 16 and RTX 20)
  and newer cards. Older cards work with `nvidia`, installed after the installation.
- **Very new hardware** may need a newer kernel than Arch Linux's stable one; it arrives with
  updates.
- Battery charge limits (Settings > Power) only work where the laptop's firmware exposes them.

## Using TarisOS

### Shortcuts

| Keys | Action |
| --- | --- |
| <kbd>SUPER</kbd> + <kbd>SPACE</kbd> | App launcher |
| <kbd>SUPER</kbd> + <kbd>RETURN</kbd> | Terminal |
| <kbd>SUPER</kbd> + <kbd>B</kbd> | Browser |
| <kbd>SUPER</kbd> + <kbd>E</kbd> | Files |
| <kbd>SUPER</kbd> + <kbd>,</kbd> | Settings |
| <kbd>SUPER</kbd> + <kbd>TAB</kbd> or <kbd>SUPER</kbd> + <kbd>`</kbd> | Window overview |
| <kbd>SUPER</kbd> + <kbd>N</kbd> | Notifications |
| <kbd>SUPER</kbd> + <kbd>A</kbd> | Show or hide the coding agent |
| <kbd>SUPER</kbd> + <kbd>V</kbd> | Clipboard history |
| <kbd>SUPER</kbd> + <kbd>K</kbd> | All keyboard shortcuts |
| Hold <kbd>fn</kbd> | Emoji picker |
| <kbd>fn</kbd> twice | Switch keyboard layout |
| <kbd>SUPER</kbd> + <kbd>L</kbd> | Lock |
| <kbd>SUPER</kbd> + <kbd>ESC</kbd> | Log out, sleep, restart or shut down |
| <kbd>PRINT</kbd> | Screenshot |
| <kbd>SUPER</kbd> + <kbd>SHIFT</kbd> + <kbd>R</kbd> | Record part of the screen |
| <kbd>CTRL</kbd> + <kbd>Q</kbd> or <kbd>SUPER</kbd> + <kbd>W</kbd> | Close the window |
| <kbd>SUPER</kbd> + <kbd>F</kbd> | Fullscreen |
| <kbd>SUPER</kbd> + <kbd>SHIFT</kbd> + <kbd>M</kbd> | Maximise |
| <kbd>SUPER</kbd> + <kbd>M</kbd> | Minimise to the dock |
| <kbd>SUPER</kbd> + <kbd>T</kbd> | Float or tile the window |
| <kbd>SUPER</kbd> + arrows | Move focus |
| <kbd>SUPER</kbd> + <kbd>1</kbd>–<kbd>9</kbd> | Go to a workspace |
| <kbd>SUPER</kbd> + <kbd>SHIFT</kbd> + <kbd>1</kbd>–<kbd>9</kbd> | Move the window to a workspace |
| <kbd>SUPER</kbd> + <kbd>S</kbd> | Show or hide the special workspace |
| Three-finger swipe sideways | Switch workspace |
| Three-finger swipe up or down | Open or close the overview |

If you'd like <kbd>SUPER</kbd> where <kbd>CTRL</kbd> is (the way <kbd>⌘</kbd> works on a Mac), Settings >
Keyboard has an option to swap the left <kbd>CTRL</kbd> and <kbd>SUPER</kbd> keys.

### Installing and updating

Apps come from the App Store in the launcher, or you can type `>install` and a name. To remove one,
type `>uninstall`, or right-click it in the app drawer.

Updates are in Settings > General > Updates. TarisOS takes a snapshot first, then updates the
system, its own packages, AUR apps and Flatpak apps in one go.

Under the hood TarisOS is Arch Linux, so `pacman`, `yay` and `flatpak` all work as you'd expect.
Install with `sudo pacman -Syu --needed <package>` rather than `-Sy` on its own, which can leave the
system half-updated.

### Encryption, backups and factory reset

To encrypt the disk, go to Settings > Security and choose *Encrypt the disk*. The computer
restarts, asks you for a new disk password, and encrypts the disk while showing its progress. After
that, your disk password is also your login.

Backups live in Settings > Backup & restore. Each one holds the whole system, everyone's files
included, and up to 20 are kept. Restoring a backup restarts the computer and puts everything back
as it was. The same page has the factory reset, which erases every account, file and backup and
starts the setup screen again.

### Displays

Settings > Displays is where you arrange your screens and set their resolution, scale, rotation and
mirroring. It's also where you pick the main display, choose which displays show the taskbar, and
turn on night light. Each monitor keeps its settings, whichever port or adapter you plug it into.

### Wallpapers

Your wallpapers live in `~/Pictures/Wallpapers`, and the ones TarisOS comes with are in its
`TarisOS` folder. Pick one in Settings > Appearance > Wallpaper & style, or run
`taris wallpaper -f <path>`.

### Hyprland

TarisOS's Hyprland configuration updates along with the system. Your own changes go in
`~/.config/hypr/user.lua`, which loads last, so anything you set there wins. Window style,
displays and keyboard are easier to change in Settings.

### The shell from a terminal

```sh
taris shell -d    # start the shell (Hyprland normally does this)
taris shell -l    # show its log
taris shell -s    # list everything it can be asked to do, for example:
taris shell mpris getActive trackTitle
```

## Configuration

Settings covers what most people want to change. Everything it saves, and everything you add
yourself, lives in your home folder and sits on top of TarisOS's defaults, so updates never
overwrite it.

| File | Holds |
| --- | --- |
| `~/.config/taris/shell.json` | The shell's options: bar, dock, launcher, notifications, idle, appearance and more |
| `~/.config/taris/monitors/<monitor>/shell.json` | Options for one display |
| `~/.config/taris/window-style.conf` | Borders, gaps, corners, animations, blur and transparency |
| `~/.config/taris/colour-overrides.json` | Your colour changes and saved themes |
| `~/.config/hypr/user.lua` | Your own Hyprland settings, shortcuts and window rules |

`shell.json` only needs the options you want to change; it reloads as soon as you save. Every
option and its default is listed in the shell's source, in
[`shell/plugin/src/Taris/Config/`](shell/plugin/src/Taris/Config/), with one file per section
(`barconfig.hpp` for `bar`, and so on). Not every option can be set per display.

Per-display folders are named after the monitor itself, so its settings follow it wherever it's
plugged in. You can list the names with:

```sh
hyprctl monitors -j | jq -r '.[].description'
```

Any `/` in a name becomes `-`. For example, this hides the bar on a Dell monitor until you move
the pointer to it:

**`~/.config/taris/monitors/Dell Inc. P2422H 7Q1KX/shell.json`**

```json
{
    "bar": {
        "persistent": false
    }
}
```

Displays other than the main one only get the bar, dock and panels if you turn them on in
Settings > Displays.

For finer control, `~/.config/taris/shell-tokens.json` adjusts the shell's internal sizes,
spacing, fonts and animation timings
([`tokens.hpp`](shell/plugin/src/Taris/Config/tokens.hpp) lists them). These are internal, so they
can change between versions.

## Removing TarisOS

There's no uninstaller. To get rid of TarisOS, back up what you need, then install another
operating system (its installer can repartition the disk), or delete TarisOS's partitions and
boot entry from a live system (`efibootmgr` removes the UEFI boot entry; mind your firmware's boot
order). Take care to check each partition before you delete it, because picking the wrong one will
erase something else.

## Getting help

When something isn't working, the logs are a good place to start: `taris shell -l` for the shell,
and `journalctl -b -p warning` for the rest of the system.

If you've found a bug in TarisOS, please check the
[existing issues](https://github.com/TarisOS/tarisOS-PC/issues) and open a new one if it isn't
there. Say what happened, what you expected and how to make it happen again, and include your PC's
details (CPU, GPU) and the output of:

```sh
uname -r; hyprctl version | head -1
pacman -Q taris taris-shell quickshell-taris taris-cli hyprland
```

Problems with the kernel or a driver belong upstream, with the
[Linux kernel](https://www.kernel.org) or the driver's project (NVIDIA, Mesa, or the Wi-Fi
driver's).

## Building TarisOS

TarisOS PC is built on an x86_64 Arch Linux machine. You build the package repository first, then
the installer ISO from it, and everything ends up in `distro/out/`.

```sh
git clone https://github.com/TarisOS/tarisOS-PC.git
cd tarisOS-PC

distro/make-signing-key.sh    # once, to create the signing key (back it up)
distro/build-repo.sh          # build and sign every package
sudo distro/build-image.sh    # build the installer ISO from that repository
```

`build-repo.sh` builds the packages in `packaging/pkgbuilds/` along with the AUR packages listed
in `distro/config.sh`, showing you any AUR PKGBUILD that has changed before building it. It
installs the tools it needs, and keeps the source of everything it builds in `distro/out/sources`,
as the GPL requires.

`build-image.sh` uses [archiso](https://github.com/archlinux/archiso) to make
`distro/out/images/tarisos-pc-x86_64.iso` and its `.sha256`: a live system with the guided
installer, bootable on UEFI and BIOS. The installer in it is
`distro/iso/airootfs/usr/local/bin/taris-install`.

To publish a release:

- Upload everything in `distro/out/repo` to the `packages` release of this repository
  ([tarisOS-PC](https://github.com/TarisOS/tarisOS-PC)). Because release assets can't be links,
  upload `taris.db`, `taris.files` and their `.sig` files as copies of the `.tar.gz` files with the
  same names.
- Publish a release of this repository, such as `v1.0.0`, with `tarisos-pc-x86_64.iso` and its
  `.sha256` from `distro/out/images`. Don't mark it as a pre-release: the download links always use
  the latest full release. GitHub accepts files up to 2 GB.

## Contributing

You can work on the shell and the desktop on any Arch Linux install:

```sh
git clone https://github.com/TarisOS/tarisOS-PC.git
cd tarisOS-PC
./install.sh
```

`install.sh` builds the shell from your checkout and installs it with TarisOS's desktop packages,
then restarts the shell and checks that it loaded. Run it again after each change. The login
screen, hardware support, snapshots and firewall only come with the full TarisOS image.

Conventions for code, packaging and documentation, and the checks to run before sending a change,
are in [`AGENTS.md`](AGENTS.md) and [`agents/skills/`](agents/skills/). They're written for people
and coding agents alike. If you develop TarisOS on a machine running it, install the `taris-dev`
package so coding agents treat the machine as a development one.

## Repository layout

| Path | Contents |
| --- | --- |
| `shell/` | The Taris shell, including the login screen and the first-boot setup |
| `music/` | Taris Music |
| `packaging/pkgbuilds/` | Every TarisOS package, TarisOS's patched builds of other packages, and packages Arch's repositories don't have |
| `packaging/hypr/` | The Hyprland configuration |
| `packaging/agents/` | Instructions for users' coding agents |
| `packaging/defaults/`, `packaging/wallpapers/` | The Taris theme, the bundled web apps, the logo and the wallpapers |
| `packaging/titlebars/` | The window title bar plugin |
| `distro/` | Builds the package repository and the installer ISO (`distro/iso/` is the archiso profile) |
| `install.sh`, `install-hypr.sh`, `install-agent-skills.sh` | Install the desktop on an existing Arch Linux system |
| `AGENTS.md`, `CLAUDE.md`, `agents/skills/` | How to work on TarisOS |

## Credits

The Taris shell started as the [Caelestia shell](https://github.com/caelestia-dots/shell) by
[@soramanew](https://github.com/soramanew) and its contributors, and much of its code is still
theirs, renamed and reworked for TarisOS. The `taris` command-line tool is built from
[Caelestia's CLI](https://github.com/caelestia-dots/cli). Many thanks to the Caelestia project.

TarisOS stands on [Arch Linux](https://archlinux.org), [Quickshell](https://quickshell.outfoxxed.me)
by [@outfoxxed](https://github.com/outfoxxed), and [Hyprland](https://hypr.land).

The wallpapers come from [wallhaven](https://wallhaven.cc/) and
[Omarchy](https://omarchy.org/). We couldn't find their original artists, but if you know who made
one, please [let us know](https://github.com/TarisOS/tarisOS-PC/issues) and we'll be happy to credit
them. If you're the artist and would rather it weren't included, we'll remove it on request, given
sufficient evidence that it's yours.

Taris Music is [Zuno](https://github.com/noFAYZ/zuno) by [@noFAYZ](https://github.com/noFAYZ) and
its contributors (Apache-2.0), built for x86_64 with TarisOS's changes, which are described in
`music/NOTICE`. Many thanks to the Zuno project.

TarisOS is an independent project and isn't affiliated with Caelestia or Zuno.

## License

TarisOS is free software, released under the [GNU General Public License v3.0](LICENSE). The
shell's notices are in [`shell/NOTICE`](shell/NOTICE). A few bundled files keep their own licences:
`shell/utils/scripts/fzf.js` (BSD-3-Clause), `shell/utils/scripts/fuzzysort.js` (MIT), and the
Google Sans Flex font (OFL). The wallpapers aren't covered by TarisOS's licence: they remain their
artists' (see [Credits](#credits)).
