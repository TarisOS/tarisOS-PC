#!/usr/bin/env python3
# Copyright (C) 2026 George Dobreff ("Witcher") and contributors
# SPDX-License-Identifier: GPL-3.0-only

"""Reads and sets the fans the kernel's hwmon drivers expose.

  fans.py read            print the fans and temperature sensors as JSON
  fans.py watch SECONDS   print them as a JSON line every SECONDS, until stopped
                          (one process for the shell to read, rather than one per reading)
  fans.py set N RPM       run fan N at RPM (between its min and max)
  fans.py set N auto      hand fan N back to the firmware
  fans.py max on|off      run every fan at maximum, or hand it back to the firmware

On an Apple Silicon Mac the controller is macsmc_hwmon; on a PC it is whatever
hwmon driver the board's Super I/O chip uses (nct6775, it87, ...). Setting a
speed needs a writable fanN_target; where the driver only exposes a PWM duty,
the fan is shown read-only (the shell's Fans service reports `control`). Some
drivers offer neither, only a mode switch (pwmN_enable: 0 maximum, 2 automatic):
that is what `max` drives, and the shell only shows it (Fans.canMax).
"""

import glob
import json
import os
import sys
import time

SMC_NAME = "macsmc_hwmon"
PARAM = "/sys/module/macsmc_hwmon/parameters/fan_control"


def read(path, default=None):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return default


def number(path):
    try:
        return int(read(path, ""))
    except ValueError:
        return None


def hwmons():
    return sorted(glob.glob("/sys/class/hwmon/hwmon*"), key=lambda p: int(p.rsplit("hwmon", 1)[1]))


def fan_controllers():
    """Every hwmon device with a fan tachometer"""
    return [h for h in hwmons() if glob.glob(h + "/fan*_input")]


def macsmc():
    for path in hwmons():
        if read(path + "/name") == SMC_NAME:
            return path
    return None


def fans():
    """Every fan of every controller, numbered from 1 in a stable order"""
    out = []
    n = 0
    for hwmon in fan_controllers():
        name = read(hwmon + "/name", "")
        device = os.path.basename(os.path.realpath(hwmon + "/device"))
        for path in sorted(glob.glob(hwmon + "/fan*_input")):
            index = os.path.basename(path)[3:].split("_")[0]
            base = hwmon + "/fan" + index
            target = base + "_target"
            enable = hwmon + "/pwm" + index + "_enable"
            n += 1
            label = read(base + "_label")
            if not label or label == "fan":
                label = (name or device or "Fan") + " fan " + index
            out.append({
                "n": n,
                "label": label,
                "rpm": number(base + "_input"),
                "min": number(base + "_min"),
                "max": number(base + "_max"),
                "target": number(target),
                "writable": os.access(target, os.W_OK),
                "mode": number(enable),
                "mode_writable": os.access(enable, os.W_OK),
                "controller": hwmon,
                "index": index,
            })
    return out


def max_switch(found):
    """The fan mode switches this account may write: maximum (0) or automatic (2)"""
    switches = [f for f in found if f["mode"] is not None and f["mode_writable"]]
    return {
        "available": bool(switches),
        "on": bool(switches) and all(f["mode"] == 0 for f in switches),
    }


# Every temperature any hwmon device reports. The id is the device's own
# name plus the channel, which stays the same across boots (hwmonN doesn't).
def temps():
    out = []
    for hwmon in hwmons():
        name = read(hwmon + "/name", "")
        # The speaker amps' sensors never change.
        if name == "tas2770":
            continue
        device = os.path.basename(os.path.realpath(hwmon + "/device"))
        for path in sorted(glob.glob(hwmon + "/temp*_input")):
            channel = os.path.basename(path).split("_")[0]
            value = number(path)
            if value is None:
                continue
            label = read(hwmon + "/" + channel + "_label")
            if not label or label == "temp":
                label = {"macsmc_battery": "Battery"}.get(name, name or device)
            out.append({"id": device + "/" + channel, "label": label, "celsius": round(value / 1000, 1)})
    return out


def snapshot():
    found = fans()
    return json.dumps({
        "present": bool(found),
        "control": read(PARAM) == "Y" or any(f["writable"] for f in found),
        "max": max_switch(found),
        "fans": found,
        "temps": temps(),
    })


def cmd_read():
    print(snapshot())


def cmd_watch(seconds):
    try:
        while True:
            print(snapshot(), flush=True)
            time.sleep(seconds)
    except (BrokenPipeError, KeyboardInterrupt):
        # The reader went away: nothing left to flush to
        os.dup2(os.open(os.devnull, os.O_WRONLY), sys.stdout.fileno())


def cmd_set(n, value):
    fan = next((f for f in fans() if f["n"] == int(n)), None)
    if fan is None:
        sys.exit("fans: no fan " + str(n))
    target = fan["controller"] + "/fan" + fan["index"] + "_target"
    if not os.path.exists(target):
        sys.exit("fans: " + target + " doesn't let this account set the speed")
    rpm = 0 if value == "auto" else int(value)
    try:
        with open(target, "w") as f:
            f.write(str(rpm))
    except OSError as e:
        sys.exit("fans: " + target + ": " + e.strerror)


def cmd_max(on):
    switches = [f for f in fans() if f["mode"] is not None and f["mode_writable"]]
    if not switches:
        sys.exit("fans: no fan mode switch lets this account change it")
    for fan in switches:
        path = fan["controller"] + "/pwm" + fan["index"] + "_enable"
        try:
            with open(path, "w") as f:
                f.write("0" if on else "2")
        except OSError as e:
            sys.exit("fans: " + path + ": " + e.strerror)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["read"]:
        cmd_read()
    elif len(args) == 2 and args[0] == "watch":
        cmd_watch(max(0.5, float(args[1])))
    elif len(args) == 3 and args[0] == "set":
        cmd_set(args[1], args[2])
    elif len(args) == 2 and args[0] == "max" and args[1] in ("on", "off"):
        cmd_max(args[1] == "on")
    else:
        sys.exit(__doc__.strip())
