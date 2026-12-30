#!/bin/sh
# Tanzanite USB-C RNDIS network gadget (10.15.19.82/24)
mount -t configfs configfs /sys/kernel/config 2>/dev/null || true
for r in /sys/class/usb_role/*/role; do
  [ -e "$r" ] && echo "device" > "$r" 2>/dev/null || true
done

G=/sys/kernel/config/usb_gadget/g1
if [ ! -d "$G" ]; then
  mkdir -p "$G" || exit 0
  echo 0x18d1 > "$G/idVendor"
  echo 0xd001 > "$G/idProduct"
  mkdir -p "$G/strings/0x409"
  echo "tanzanite-linux" > "$G/strings/0x409/serialnumber"
  echo "Redmi" > "$G/strings/0x409/manufacturer"
  echo "Tanzanite Linux Desktop" > "$G/strings/0x409/product"
  mkdir -p "$G/configs/c.1/strings/0x409"
  echo "RNDIS" > "$G/configs/c.1/strings/0x409/configuration"
  mkdir -p "$G/functions/rndis.usb0"
  echo "02:11:22:33:44:55" > "$G/functions/rndis.usb0/host_addr" 2>/dev/null || true
  echo "02:11:22:33:44:56" > "$G/functions/rndis.usb0/dev_addr" 2>/dev/null || true
  ln -sf "$G/functions/rndis.usb0" "$G/configs/c.1/"
fi

UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1)
if [ -n "$UDC" ]; then
  echo "$UDC" > "$G/UDC" 2>/dev/null || true
  sleep 1
  ip link set usb0 up 2>/dev/null || ifconfig usb0 up 2>/dev/null || true
  ip addr replace 10.15.19.82/24 dev usb0 2>/dev/null || ifconfig usb0 10.15.19.82 netmask 255.255.255.0 up 2>/dev/null || true
fi
exit 0
