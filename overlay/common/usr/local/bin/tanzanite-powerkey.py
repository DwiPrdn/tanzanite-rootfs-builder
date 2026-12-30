#!/usr/bin/env python3
"""Phone-style short-press Power button AMOLED screen on/off toggle for Tanzanite."""
import os, re, struct, subprocess, time

BL_PATH = "/sys/class/backlight/lcd-backlight/brightness"
EV_FMT = "llHHi"
EV_SIZE = struct.calcsize(EV_FMT)
EV_KEY = 1
KEY_POWER = 116


def find_power_event():
    try:
        txt = open("/proc/bus/input/devices").read()
        for blk in txt.split("\n\n"):
            if "mtk-pmic-keys" in blk:
                m = re.search(r"event(\d+)", blk)
                if m:
                    return f"/dev/input/event{m.group(1)}"
    except Exception:
        pass
    return "/dev/input/event2"


def get_bl():
    try:
        return int(open(BL_PATH).read().strip())
    except Exception:
        return 0


def set_bl(val):
    try:
        with open(BL_PATH, "w") as f:
            f.write(str(max(0, min(4095, int(val)))))
    except Exception:
        pass


def set_mutter_powersave(mode):
    if not os.path.exists("/run/user/1000/bus"):
        return
    try:
        subprocess.run(
            ["sudo", "-u", "tanzanite", "env", "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus",
             "busctl", "--user", "call", "org.gnome.Mutter.DisplayConfig",
             "/org/gnome/Mutter/DisplayConfig", "org.freedesktop.DBus.Properties",
             "Set", "ssv", "org.gnome.Mutter.DisplayConfig", "PowerSaveMode", "i", str(mode)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2
        )
    except Exception:
        pass


def main():
    for _ in range(30):
        dev = find_power_event()
        if os.path.exists(dev):
            break
        time.sleep(0.5)
    saved_bl = get_bl() or 400
    press_ts = None
    print(f"[tanzanite-powerkey] Listening on {dev} (initial bl={get_bl()})", flush=True)
    with open(dev, "rb") as f:
        while True:
            data = f.read(EV_SIZE)
            if len(data) < EV_SIZE:
                time.sleep(0.5)
                continue
            _, _, ev_type, code, value = struct.unpack(EV_FMT, data)
            if ev_type == EV_KEY and code == KEY_POWER:
                if value == 1:
                    press_ts = time.monotonic()
                elif value == 0 and press_ts is not None:
                    dur = time.monotonic() - press_ts
                    press_ts = None
                    if dur < 1.5:
                        cur = get_bl()
                        if cur > 0:
                            saved_bl = cur
                            set_mutter_powersave(1)
                            set_bl(0)
                        else:
                            set_mutter_powersave(0)
                            set_bl(saved_bl if saved_bl >= 50 else 400)


if __name__ == "__main__":
    main()
