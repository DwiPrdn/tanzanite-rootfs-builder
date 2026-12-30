#!/bin/sh
# Tanzanite MT6789 CONNSYS Wi-Fi (wlan0) & Bluetooth bring-up
# Gracefully skips if user has not yet copied device firmware to /lib/firmware
[ -e /sys/class/net/wlan0 ] && exit 0
if [ ! -f /lib/firmware/WMT_SOC.cfg ]; then
  echo "[tanzanite-wifi] /lib/firmware/WMT_SOC.cfg not found; skipping Wi-Fi/BT firmware load."
  exit 0
fi

modprobe clkbuf 2>/dev/null || true
modprobe ccci_util_lib 2>/dev/null || true
modprobe wmt_drv || exit 0

for i in $(seq 1 50); do
  [ -e /dev/wmtdetect ] && break
  sleep 0.1
done

python3 - << "PYEOF"
import fcntl, os, struct, ctypes, time
fd = os.open("/dev/wmtdetect", os.O_RDWR)
fcntl.ioctl(fd, 0x8004770a, 0)
fcntl.ioctl(fd, 0x40047701, 0x6789)
fcntl.ioctl(fd, 0x80047704, 0x6789)
os.close(fd)
for _ in range(50):
    if os.path.exists("/dev/stpwmt"): break
    time.sleep(0.1)
sfd = os.open("/dev/stpwmt", os.O_RDWR)
cfg = ctypes.create_string_buffer(b"WMT_SOC.cfg", 256)
fcntl.ioctl(sfd, 0xc008a015, cfg)
fcntl.ioctl(sfd, 0x4004a005, 0x23)
for ptype, addr, name in [
    (0, (0x00, 0x00, 0x17, 0xf0), b"soc2_2_ram_bt_1d_1_hdr.bin"),
    (3, (0x00, 0x00, 0x2a, 0xf0), b"soc2_2_ram_wifi_1d_1_hdr.bin"),
    (4, (0x00, 0x00, 0x00, 0xf0), b"soc2_2_ram_mcu_1d_1_hdr.bin"),
]:
    fcntl.ioctl(sfd, 0x4008a01f, bytearray(struct.pack("<I4B256s", ptype, *addr, name)))
os.close(sfd)
PYEOF

modprobe wmt_chrdev_wifi WIFI_major=155 || true
modprobe wlan_drv_gen4m_6789 || true
modprobe bt_drv_connac1x 2>/dev/null || true

python3 - << "PYEOF"
import os, select, threading, time
sfd = os.open("/dev/stpwmt", os.O_RDWR)
stop = False
def responder():
    while not stop:
        r, _, _ = select.select([sfd], [], [], 0.2)
        if sfd in r:
            try:
                cmd = os.read(sfd, 256)
                if cmd: os.write(sfd, b"ok")
            except OSError:
                break
t = threading.Thread(target=responder, daemon=True)
t.start()
try:
    if os.path.exists("/lib/firmware/WIFI_NVRAM.bin"):
        nv = open("/lib/firmware/WIFI_NVRAM.bin", "rb").read()
        with open("/dev/wmtWifi", "wb", buffering=0) as wf:
            wf.write(b"WR-BUF:NVRAM" + nv)
        time.sleep(0.2)
    with open("/dev/wmtWifi", "wb", buffering=0) as wf:
        wf.write(b"1")
finally:
    time.sleep(1.5)
    stop = True
    t.join(timeout=1)
    os.close(sfd)
PYEOF
exit 0
