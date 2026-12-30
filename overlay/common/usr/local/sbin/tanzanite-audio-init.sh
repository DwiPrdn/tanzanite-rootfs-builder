#!/bin/sh
# Tanzanite MT6789 / MT6366 stereo speaker ALSA gain fix
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  [ -d /proc/asound/card0 ] && break
  sleep 0.5
done
if command -v amixer >/dev/null 2>&1; then
  amixer -c 0 set "Lineout" 18 >/dev/null 2>&1 || true
  amixer -c 0 set "Handset" 18 >/dev/null 2>&1 || true
  amixer -c 0 set "Headset" 18 >/dev/null 2>&1 || true
  amixer -c 0 set "ADDA_DL_GAIN" 65535 >/dev/null 2>&1 || true
fi
exit 0
