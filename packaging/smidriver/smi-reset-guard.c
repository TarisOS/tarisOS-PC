// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

/*
 * smi-reset-guard: skip SMIUSBDisplayManager's USB device reset while it starts.
 *
 * The daemon calls libusb_reset_device() unconditionally right after opening the
 * adapter (SMIDev::optionCheckFwVersion, DevManager::device_open_set,
 * DevManager::reset_dev_handle). That reset re-enumerates the USB device, so the
 * daemon's own libusb hotplug handler sees a detach and tears down the SMIDev
 * while the PnP/encoder threads are still using it - the segfaults in
 * removeDevbyLibusb/cleanDevice. The re-enumeration is also what forces
 * Hyprland to destroy and recreate the evdi screens, which in turn crashes the
 * shell.
 *
 * The device is freshly enumerated at boot, so the startup reset is redundant.
 * Resets after the startup window are left alone so the daemon can still
 * recover a hung device at runtime.
 *
 * Loaded with LD_PRELOAD next to libevdi-nullfix.so.
 */

#define _GNU_SOURCE

#include <dlfcn.h>
#include <stdbool.h>
#include <time.h>

typedef struct libusb_device_handle libusb_device_handle;
typedef int (*reset_fn)(libusb_device_handle *);

static reset_fn realReset;
static struct timespec startTime;

// Seconds after process start during which resets are skipped.
#define STARTUP_SECONDS 20

static bool inStartup(void) {
	struct timespec now;
	clock_gettime(CLOCK_MONOTONIC, &now);
	return (now.tv_sec - startTime.tv_sec) < STARTUP_SECONDS;
}

int libusb_reset_device(libusb_device_handle *handle) {
	if (inStartup())
		return 0; // LIBUSB_SUCCESS: pretend the reset happened

	if (!realReset)
		realReset = (reset_fn)dlsym(RTLD_NEXT, "libusb_reset_device");
	return realReset ? realReset(handle) : 0;
}

__attribute__((constructor)) static void init(void) {
	clock_gettime(CLOCK_MONOTONIC, &startTime);
	realReset = (reset_fn)dlsym(RTLD_NEXT, "libusb_reset_device");
}
