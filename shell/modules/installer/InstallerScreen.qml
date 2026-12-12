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

// The installer's steps on one screen: the wallpaper blurred behind a card, like the lock screen
Item {
    id: root

    required property ShellScreen screen
    required property InstallerState installer

    readonly property list<string> titles: ["", Tr.tr("Disk"), Tr.tr("Partitioning"), Tr.tr("Encryption"), Tr.tr("Install"), Tr.tr("Installing"), Tr.tr("Installed")]

    readonly property bool partitionReady: {
        if (!installer.manual) {
            if (installer.disk === "")
                return false;
            if (!installer.alongside)
                return true;
            // The free space, and an EFI partition to share
            return installer.biggestFree >= 20 * 1024 * 1024 * 1024 && (!installer.uefi || (installer.diskInfo !== null && installer.diskInfo.esp !== ""));
        }
        if (installer.uefi && installer.espPart === "")
            return false;
        return installer.rootPart !== "" || installer.createRegion !== null;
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

        Keys.onEscapePressed: root.back()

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

                    StyledText {
                        Layout.fillWidth: true
                        text: installer.diskInfo ? installer.diskInfo.partitions.map(p => p.name.replace("/dev/", "") + "  " + root.size(p.size) + "  " + (p.fstype || "-")).join("\n") : ""
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurfaceVariant
                        wrapMode: Text.Wrap
                        maximumLineCount: 8
                        elide: Text.ElideRight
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
                        items: {
                            const out = [{
                                    key: "erase",
                                    label: Tr.tr("Use the whole disk"),
                                    detail: Tr.tr("Everything on it is erased")
                                }];
                            if (installer.biggestFree >= 20 * 1024 * 1024 * 1024)
                                out.push({
                                    key: "alongside",
                                    label: Tr.tr("Use the free space"),
                                    detail: Tr.tr("What's on the disk is kept") + " · " + root.size(installer.biggestFree)
                                });
                            return out;
                        }
                        current: installer.alongside ? "alongside" : "erase"
                        onChosen: item => installer.alongside = item.key === "alongside"
                    }

                    // Manual: the EFI partition, then the root
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: installer.manual
                        spacing: Tokens.spacing.medium

                        StyledText {
                            visible: installer.uefi
                            text: Tr.tr("EFI partition")
                            font: Tokens.font.title.small
                        }

                        PickList {
                            Layout.fillWidth: true
                            visible: installer.uefi
                            items: installer.partitions.filter(p => p.fstype === "vfat").map(p => ({
                                        key: p.name,
                                        label: p.name,
                                        detail: root.size(p.size) + (p.mountpoints.length ? " · " + p.mountpoints.join(", ") : "")
                                    }))
                            current: installer.espPart
                            onChosen: item => installer.espPart = item.key
                        }

                        StyledText {
                            text: Tr.tr("Root partition")
                            font: Tokens.font.title.small
                        }

                        PickList {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            items: installer.partitions.map(p => ({
                                        key: p.name,
                                        label: p.name,
                                        detail: root.size(p.size) + " · " + (p.fstype || Tr.tr("empty"))
                                    })).concat(installer.freeRegions.map(f => ({
                                            key: "free:" + f.start,
                                            label: Tr.tr("Free space"),
                                            detail: root.size(f.size),
                                            region: f
                                        })))
                            current: installer.createRegion ? ("free:" + installer.createRegion.start) : installer.rootPart
                            onChosen: item => {
                                if (item.region) {
                                    installer.createRegion = {
                                        start: item.region.start,
                                        end: item.region.end
                                    };
                                    installer.rootPart = "";
                                } else {
                                    installer.createRegion = null;
                                    installer.rootPart = item.key;
                                }
                            }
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
                        visible: installer.manual
                        text: Tr.tr("Root") + ": " + (installer.rootPart || (installer.createRegion ? Tr.tr("new in free space") : "-"))
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.manual && installer.rootPart !== ""
                        text: Tr.tr("The root partition is formatted: everything on it is erased")
                        color: Colours.palette.m3error
                        font: Tokens.font.body.medium
                        wrapMode: Text.Wrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !installer.manual
                        text: Tr.tr("Root") + ": " + Tr.tr("new partition")
                        font: Tokens.font.body.large
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: installer.uefi
                        text: Tr.trCtx("EFI", "partition") + ": " + (installer.espPart || (installer.manual ? "-" : Tr.tr("the disk's own")))
                        font: Tokens.font.body.large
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

    // A list to pick one from
    component PickList: StyledRect {
        id: list

        property list<var> items: []
        property string current

        signal chosen(item: var)

        implicitHeight: Math.min(200, items.length * 56 + Tokens.padding.small * 2)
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
