// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Taris.Config
import Taris.I18n
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.images
import qs.services
import qs.modules.nexus.common

// The installer's steps on one screen: the wallpaper blurred behind a card, like the lock screen
Item {
    id: root

    required property ShellScreen screen
    required property InstallerState installer

    readonly property list<string> titles: ["", Tr.tr("Disk"), Tr.tr("Partitioning"), Tr.tr("Encryption"), Tr.tr("Install"), Tr.tr("Installing"), Tr.tr("Installed")]

    // Enough free space for the root (20 GB), TarisOS's own EFI partition (1 GB) and, when
    // hibernation is on, the swap it writes the memory's image to
    readonly property real minSpace: 21 * 1024 * 1024 * 1024 + (installer.hibernate ? installer.swapSize : 0)

    readonly property bool partitionReady: {
        if (!installer.manual)
            return installer.disk !== "" && (!installer.alongside || installer.biggestFree >= root.minSpace);
        return installer.manualReady;
    }

    readonly property bool canNext: {
        switch (installer.step) {
        case InstallerState.Welcome:
            return true;
        case InstallerState.Disk:
            return installer.disk !== "";
        case InstallerState.Partition:
            return partitionReady;
        case InstallerState.Encryption:
            return !installer.encrypt || installer.passwordReady;
        case InstallerState.Confirm:
            return true;
        default:
            return false;
        }
    }

    function next(): void {
        if (installer.working || !canNext)
            return;
        if (installer.step === InstallerState.Confirm)
            installer.install();
        else if (installer.step < InstallerState.Confirm)
            installer.step++;
    }

    function back(): void {
        if (installer.step > InstallerState.Welcome && (installer.step < InstallerState.Installing || (installer.step === InstallerState.Installing && installer.error !== "")))
            installer.step--;
    }

    function size(bytes: real): string {
        if (bytes >= 1024 * 1024 * 1024)
            return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB";
        return Math.round(bytes / (1024 * 1024)) + " MB";
    }

    CachingImage {
        anchors.fill: parent
        path: `${Wallpapers.builtinDir}/1.webp`
    }

    StyledClippingRect {
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        radius: card.radius

        CachingImage {
            x: -parent.x
            y: -parent.y
            width: root.width
            height: root.height
            path: `${Wallpapers.builtinDir}/1.webp`

            layer.enabled: true
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 64
                blurMultiplier: 1
            }
        }
    }

    StyledRect {
        id: card

        anchors.centerIn: parent
        width: Math.round(parent.width * 0.82)
        height: Math.round(parent.height * 0.82)

        radius: Tokens.rounding.extraLarge * 1.5
        color: Qt.alpha(Colours.palette.m3surface, 0.9)
        focus: true

        Keys.onEscapePressed: installer.pendingDelete !== "" ? installer.cancelDelete() : root.back()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLargeIncreased
            spacing: Tokens.spacing.large

            RowLayout {
                Layout.fillWidth: true
                visible: installer.step !== InstallerState.Welcome
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.fillWidth: true
                    text: root.titles[installer.step] ?? ""
                    font: Tokens.font.headline.medium
                    elide: Text.ElideRight
                }

                Row {
                    spacing: Tokens.spacing.small

                    Repeater {
                        model: 4

                        StyledRect {
                            required property int index

                            readonly property int stepIndex: installer.step - InstallerState.Disk

                            implicitWidth: index === stepIndex ? Tokens.padding.large * 2 : Tokens.padding.small * 2
                            implicitHeight: Tokens.padding.small * 2
                            radius: Tokens.rounding.full
                            color: index <= stepIndex ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHighest

                            Behavior on implicitWidth {
                                Anim {}
                            }
                        }
                    }
                }
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: installer.step

                // Welcome
                Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: Tokens.spacing.medium

                        Logo {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.bottomMargin: Tokens.spacing.large
                            implicitWidth: Math.round(implicitHeight * 128 / 117)
                            implicitHeight: Math.min(160, Math.round(card.height * 0.25))
                        }

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Tr.tr("Install TarisOS")
                            font: Tokens.font.headline.large
                            wrapMode: Text.Wrap
                        }
                    }
                }

                // Disk
                ColumnLayout {
                    spacing: Tokens.spacing.medium

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.disks.length === 0
                        text: installer.error !== "" ? installer.error : Tr.tr("No disks found")
                        color: Colours.palette.m3error
                        font: Tokens.font.body.medium
                        wrapMode: Text.Wrap
                    }

                    PickList {
                        id: diskList

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        items: installer.disks.map(d => ({
                                    key: d.name,
                                    label: d.name + (d.model ? "  " + d.model : ""),
                                    detail: root.size(d.size) + " · " + d.partitions.length + " " + Tr.tr("partitions") + " · " + root.size(Math.max(0, ...d.free.map(f => f.size))) + " " + Tr.tr("free")
                                }))
                        current: installer.disk
                        onChosen: item => installer.disk = item.key
                    }
                }

                // Partitioning
                ColumnLayout {
                    spacing: Tokens.spacing.medium

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        TextButton {
                            Layout.fillWidth: true
                            type: installer.manual ? TextButton.Text : TextButton.Filled
                            text: Tr.tr("Automatic")
                            onClicked: installer.manual = false
                        }

                        TextButton {
                            Layout.fillWidth: true
                            type: installer.manual ? TextButton.Filled : TextButton.Text
                            text: Tr.tr("Manual")
                            onClicked: installer.manual = true
                        }
                    }

                    // Automatic: the whole disk, or its free space
                    PickList {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !installer.manual
                        items: [{
                                key: "erase",
                                label: Tr.tr("Use the whole disk"),
                                detail: Tr.tr("Everything on it is erased")
                            }, {
                                key: "alongside",
                                label: Tr.tr("Install beside another system"),
                                detail: installer.biggestFree >= root.minSpace ? Tr.tr("What's on the disk is kept") + " · " + root.size(installer.biggestFree) + " " + Tr.tr("free") : Tr.tr("No free space: 21 GB needed")
                            }]
                        current: installer.alongside ? "alongside" : "erase"
                        onChosen: item => installer.alongside = item.key === "alongside"
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !installer.manual && installer.alongside && installer.biggestFree < root.minSpace
                        text: Tr.tr("There's no free space of at least %1. Make some in the other system first, or use manual partitioning to resize or delete a partition.").arg(root.size(root.minSpace))
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        wrapMode: Text.Wrap
                    }

                    ToggleRow {
                        Layout.fillWidth: true
                        text: Tr.tr("Hibernation")
                        subtext: Tr.tr("Makes a %1 swap for the memory's image").arg(root.size(installer.swapSize))
                        checked: installer.hibernate
                        onToggled: installer.hibernate = checked
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual && installer.hibernate && (installer.manualUse.swap === "" || ((installer.partitions.find(p => p.name === installer.manualUse.swap)?.size ?? 0) < installer.swapSize))
                        text: Tr.tr("Assign a swap partition of at least %1 for hibernation").arg(root.size(installer.swapSize))
                        color: Colours.palette.m3error
                        font: Tokens.font.body.small
                        wrapMode: Text.Wrap
                    }

                    // Manual: the user's own layout. Every partition and free region is listed,
                    // and only what they act on is written.
                    ColumnLayout {
                        id: manualPane

                        readonly property bool selectedIsFree: installer.manualSelected.startsWith("free:")
                        readonly property var selectedRegion: selectedIsFree ? (installer.freeRegions.find(f => "free:" + f.start === installer.manualSelected) ?? null) : null
                        readonly property string selectedPart: selectedIsFree ? "" : installer.manualSelected

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: installer.manual
                        spacing: Tokens.spacing.small

                        PickList {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            items: installer.partitions.map(p => ({
                                        key: p.name,
                                        label: p.name.replace("/dev/", "") + "  ·  " + root.size(p.size),
                                        detail: [
                                            p.fstype || Tr.tr("empty"),
                                            p.mountpoints.join(", "),
                                            installer.roleOf(p.name)
                                        ].filter(s => s).join("  ·  ")
                                    })).concat(installer.freeRegions.map(f => ({
                                            key: "free:" + f.start,
                                            label: Tr.tr("Free space"),
                                            detail: installer.pendingCreate && installer.pendingCreate.start === f.start ? Tr.tr("creating…") : root.size(f.size),
                                            region: f
                                        })))
                            current: installer.manualSelected
                            onChosen: item => {
                                installer.manualSelected = item.key;
                                if (item.region) {
                                    createSizeField.text = (item.region.size / (1024 * 1024 * 1024)).toFixed(1);
                                    return;
                                }
                                const p = installer.partitions.find(x => x.name === item.key);
                                resizeField.text = p ? (p.size / (1024 * 1024 * 1024)).toFixed(1) : "";
                            }
                        }

                        // What an existing partition is for
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.extraSmall
                            visible: !manualPane.selectedIsFree && manualPane.selectedPart !== ""

                            TextButton {
                                text: Tr.tr("Root")
                                onClicked: installer.assign("root", manualPane.selectedPart, "btrfs")
                            }

                            TextButton {
                                text: Tr.tr("EFI")
                                onClicked: installer.assign("esp", manualPane.selectedPart, "")
                            }

                            TextButton {
                                text: Tr.tr("EFI (format)")
                                onClicked: installer.assign("esp", manualPane.selectedPart, "fat32")
                            }

                            TextButton {
                                text: Tr.tr("Home")
                                onClicked: installer.assign("home", manualPane.selectedPart, "")
                            }

                            TextButton {
                                text: Tr.tr("Home (format)")
                                onClicked: installer.assign("home", manualPane.selectedPart, "btrfs")
                            }

                            TextButton {
                                text: Tr.tr("Swap")
                                onClicked: installer.assign("swap", manualPane.selectedPart, "swap")
                            }

                            TextButton {
                                text: Tr.tr("Delete")
                                disabled: installer.busy
                                onClicked: installer.askDelete(manualPane.selectedPart)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: !manualPane.selectedIsFree && manualPane.selectedPart !== ""

                            StyledTextField {
                                id: resizeField

                                Layout.fillWidth: true
                                placeholderText: Tr.tr("New size in GB")
                            }

                            TextButton {
                                text: Tr.tr("Resize")
                                disabled: installer.busy
                                onClicked: {
                                    const gb = parseFloat(resizeField.text);
                                    if (!isNaN(gb))
                                        installer.resizePartition(manualPane.selectedPart, Math.round(gb * 1024 * 1024 * 1024));
                                }
                            }
                        }

                        // A new partition in the free space: its size, then what it is for
                        RowLayout {
                            Layout.fillWidth: true
                            visible: manualPane.selectedIsFree && manualPane.selectedRegion !== null

                            StyledTextField {
                                id: createSizeField

                                Layout.fillWidth: true
                                placeholderText: Tr.tr("Size in GB (the whole free space if empty)")
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.extraSmall
                            visible: manualPane.selectedIsFree && manualPane.selectedRegion !== null

                            TextButton {
                                text: Tr.tr("Root here")
                                disabled: installer.busy
                                onClicked: installer.createPartition("root", manualPane.selectedRegion, parseFloat(createSizeField.text))
                            }

                            TextButton {
                                text: Tr.tr("EFI here")
                                disabled: installer.busy
                                onClicked: installer.createPartition("esp", manualPane.selectedRegion, parseFloat(createSizeField.text))
                            }

                            TextButton {
                                text: Tr.tr("Home here")
                                disabled: installer.busy
                                onClicked: installer.createPartition("home", manualPane.selectedRegion, parseFloat(createSizeField.text))
                            }

                            TextButton {
                                text: Tr.tr("Swap here")
                                disabled: installer.busy
                                onClicked: installer.createPartition("swap", manualPane.selectedRegion, parseFloat(createSizeField.text))
                            }
                        }

                        // What is being done to the disk right now
                        StyledText {
                            Layout.fillWidth: true
                            visible: installer.busy
                            text: {
                                const op = installer.currentOp;
                                if (!op)
                                    return Tr.tr("Changing the disk…");
                                const names = {
                                    root: Tr.tr("root"),
                                    esp: Tr.trCtx("EFI", "partition"),
                                    home: Tr.tr("home"),
                                    swap: Tr.tr("swap")
                                };
                                if (op.kind === "delete")
                                    return Tr.tr("Deleting %1…").arg(String(op.part).replace("/dev/", ""));
                                if (op.role)
                                    return Tr.tr("Making the %1 partition…").arg(names[op.role] ?? op.role);
                                return Tr.tr("Resizing %1…").arg(String(op.req.part).replace("/dev/", ""));
                            }
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: {
                                const names = {
                                    root: Tr.tr("Root"),
                                    esp: Tr.trCtx("EFI", "partition"),
                                    home: Tr.tr("Home"),
                                    swap: Tr.tr("Swap")
                                };
                                const parts = [];
                                for (const role of ["root", "esp", "home", "swap"])
                                    if (installer.manualUse[role])
                                        parts.push(names[role] + ": " + installer.manualUse[role].replace("/dev/", ""));
                                return parts.join("  ·  ");
                            }
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            wrapMode: Text.Wrap
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: installer.partitionError !== ""
                            text: installer.partitionError
                            color: Colours.palette.m3error
                            font: Tokens.font.body.small
                            wrapMode: Text.Wrap
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: Tr.tr("Deleting or formatting erases what is on that partition.")
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            wrapMode: Text.Wrap
                        }
                    }
                }

                // Encryption
                ColumnLayout {
                    spacing: Tokens.spacing.medium

                    RowLayout {
                        Layout.fillWidth: true

                        StyledText {
                            Layout.fillWidth: true
                            text: Tr.tr("Encrypt the disk")
                            font: Tokens.font.title.medium
                        }

                        StyledSwitch {
                            checked: installer.encrypt
                            onToggled: installer.encrypt = checked
                        }
                    }

                    StyledTextField {
                        Layout.fillWidth: true
                        visible: installer.encrypt
                        leadingIcon: "password"
                        placeholderText: Tr.tr("Disk password")
                        echoMode: TextInput.Password
                        onTextChanged: installer.password = text
                    }

                    StyledTextField {
                        Layout.fillWidth: true
                        visible: installer.encrypt
                        leadingIcon: "password"
                        placeholderText: Tr.tr("Disk password again")
                        echoMode: TextInput.Password
                        isError: text !== "" && text !== installer.password
                        errorText: Tr.tr("The passwords don't match")
                        onTextChanged: installer.passwordAgain = text
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.encrypt && installer.hibernate && installer.manual && installer.manualUse.swap !== ""
                        text: Tr.tr("The swap partition isn't encrypted: the hibernation image on it isn't protected by the disk password")
                        color: Colours.palette.m3error
                        font: Tokens.font.body.small
                        wrapMode: Text.Wrap
                    }
                }

                // Confirm
                ColumnLayout {
                    spacing: Tokens.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.tr("Disk") + ": " + (installer.disk || "-")
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.tr("Partitioning") + ": " + (installer.manual ? Tr.tr("manual") : installer.alongside ? Tr.tr("the free space") : Tr.tr("the whole disk"))
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !installer.manual
                        text: Tr.tr("Root") + ": " + (installer.alongside ? Tr.tr("new partition in the free space") : Tr.tr("new partition"))
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !installer.manual && installer.uefi
                        text: Tr.trCtx("EFI", "partition") + ": " + (installer.alongside ? Tr.tr("new in the free space") : Tr.tr("new partition"))
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual
                        text: Tr.tr("Root") + ": " + (installer.manualUse.root || "-") + (installer.manualUse.root ? " (" + Tr.tr("formatted") + ")" : "")
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual && installer.uefi
                        text: Tr.trCtx("EFI", "partition") + ": " + (installer.manualUse.esp || "-")
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual && installer.manualUse.home !== ""
                        text: Tr.tr("Home") + ": " + installer.manualUse.home
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual && installer.manualUse.swap !== ""
                        text: Tr.tr("Swap") + ": " + installer.manualUse.swap
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.hibernate
                        text: Tr.tr("Hibernation") + ": " + root.size(installer.swapSize)
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.alongside && !installer.manual
                        text: Tr.tr("Only free space is used: nothing already on the disk is changed")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.medium
                        wrapMode: Text.Wrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.tr("Encryption") + ": " + (installer.encrypt ? "LUKS2" : Tr.tr("none"))
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.error !== ""
                        text: installer.error
                        color: Colours.palette.m3error
                        font: Tokens.font.body.medium
                        wrapMode: Text.Wrap
                    }

                    Item {
                        Layout.fillHeight: true
                    }
                }

                // Installing
                Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: Tokens.spacing.large

                        StyledProgressBar {
                            Layout.fillWidth: true
                            value: installer.progress / 100
                        }

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: installer.message
                            font: Tokens.font.title.medium
                            wrapMode: Text.Wrap
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: installer.error !== ""
                            horizontalAlignment: Text.AlignHCenter
                            text: installer.error
                            color: Colours.palette.m3error
                            font: Tokens.font.body.medium
                            wrapMode: Text.Wrap
                        }
                    }
                }

                // Done
                Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: Tokens.spacing.large

                        MaterialIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: "check_circle"
                            color: Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.extraLarge
                        }

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Tr.tr("TarisOS is installed")
                            font: Tokens.font.headline.medium
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: installer.step !== InstallerState.Done && (installer.step !== InstallerState.Installing || installer.error !== "")
                spacing: Tokens.spacing.small

                TextButton {
                    visible: installer.step > InstallerState.Welcome
                    type: TextButton.Text
                    isRound: true
                    horizontalPadding: Tokens.padding.largeIncreased
                    verticalPadding: Tokens.padding.medium
                    text: Tr.trCtx("Back", "button")
                    onClicked: root.back()
                }

                Item {
                    Layout.fillWidth: true
                }

                TextButton {
                    visible: installer.step === InstallerState.Disk || installer.step === InstallerState.Partition
                    type: TextButton.Text
                    isRound: true
                    horizontalPadding: Tokens.padding.largeIncreased
                    verticalPadding: Tokens.padding.medium
                    text: Tr.tr("Refresh")
                    onClicked: installer.refresh()
                }

                TextButton {
                    visible: installer.step !== InstallerState.Installing
                    type: TextButton.Filled
                    isRound: true
                    horizontalPadding: Tokens.padding.largeIncreased
                    verticalPadding: Tokens.padding.medium
                    disabled: !root.canNext
                    text: installer.step === InstallerState.Confirm ? Tr.tr("Install") : Tr.trCtx("Next", "button")
                    onClicked: root.next()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: installer.step === InstallerState.Done

                Item {
                    Layout.fillWidth: true
                }

                TextButton {
                    type: TextButton.Filled
                    isRound: true
                    horizontalPadding: Tokens.padding.largeIncreased
                    verticalPadding: Tokens.padding.medium
                    text: Tr.tr("Restart")
                    onClicked: installer.restart()
                }
            }
        }
    }

    // Asked before a partition is deleted: it is gone at once, not at install
    MouseArea {
        id: deleteDialog

        anchors.fill: parent
        visible: installer.pendingDelete !== ""
        hoverEnabled: true
        onClicked: installer.cancelDelete()

        StyledRect {
            anchors.fill: parent
            color: Qt.alpha(Colours.palette.m3scrim, 0.5)
        }

        StyledRect {
            anchors.centerIn: parent
            width: Math.min(parent.width - Tokens.padding.extraLargeIncreased, dialogColumn.implicitWidth + Tokens.padding.extraExtraLarge)
            height: dialogColumn.implicitHeight + Tokens.padding.extraExtraLarge
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.m3surfaceContainerHigh

            // Clicks on the card itself don't close it
            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: dialogColumn

                anchors.fill: parent
                anchors.margins: Tokens.padding.large * 1.5
                spacing: Tokens.spacing.medium

                StyledText {
                    text: Tr.tr("Delete partition?")
                    font: Tokens.font.body.large
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Tr.tr("Everything on %1 will be permanently deleted.").arg(installer.pendingDelete.replace("/dev/", ""))
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                }

                RowLayout {
                    Layout.topMargin: Tokens.spacing.medium
                    Layout.alignment: Qt.AlignRight
                    spacing: Tokens.spacing.medium

                    TextButton {
                        text: Tr.trCtx("Cancel", "button")
                        type: TextButton.Text
                        onClicked: installer.cancelDelete()
                    }

                    TextButton {
                        text: Tr.trCtx("Delete", "button")
                        type: TextButton.Text
                        onClicked: installer.confirmDelete()
                    }
                }
            }
        }
    }

    // A list to pick one from
    component PickList: StyledRect {
        id: list

        property list<var> items: []
        property string current

        signal chosen(item: var)

        implicitHeight: Math.min(200, items.length * 56 + Tokens.padding.small * 2)
        // Never collapse to nothing when the card is short (a filled layout would otherwise)
        Layout.minimumHeight: Math.min(120, implicitHeight)
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainer
        clip: true

        StyledListView {
            id: view

            anchors.fill: parent
            anchors.margins: Tokens.padding.small
            spacing: Tokens.spacing.extraSmall / 2
            boundsBehavior: Flickable.StopAtBounds

            model: ScriptModel {
                values: list.items
            }

            delegate: Item {
                id: row

                required property var modelData
                readonly property bool isCurrent: modelData.key === list.current

                width: view.width
                implicitHeight: column.implicitHeight + Tokens.padding.medium * 2

                StyledRect {
                    anchors.fill: parent
                    radius: Tokens.rounding.medium
                    color: row.isCurrent ? Colours.palette.m3secondaryContainer : "transparent"
                }

                StateLayer {
                    radius: Tokens.rounding.medium
                    onClicked: list.chosen(row.modelData)
                }

                ColumnLayout {
                    id: column

                    anchors.left: parent.left
                    anchors.right: check.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Tokens.padding.large
                    anchors.rightMargin: Tokens.spacing.small
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        color: row.isCurrent ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: row.modelData.detail ?? ""
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }
                }

                MaterialIcon {
                    id: check

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.rightMargin: Tokens.padding.large
                    text: "check"
                    visible: row.isCurrent
                    color: Colours.palette.m3onSecondaryContainer
                }
            }
        }
    }
}
