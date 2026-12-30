#!/usr/bin/env bash
# Auto-adapts Tanzanite hardware daemons & desktop quirks to systemd or OpenRC inside $ROOTFS
set -euo pipefail

ROOTFS="${1:?Usage: install-overlay.sh <rootfs_dir> <distro> <desktop>}"
DISTRO="${2:-unknown}"
DESKTOP="${3:-minimal}"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "[overlay] Installing common Tanzanite overlay into $ROOTFS ($DISTRO / $DESKTOP)"

mkdir -p \
  "$ROOTFS/etc/environment.d" \
  "$ROOTFS/etc/profile.d" \
  "$ROOTFS/etc/modprobe.d" \
  "$ROOTFS/etc/udev/rules.d" \
  "$ROOTFS/etc/X11/xorg.conf.d" \
  "$ROOTFS/usr/local/bin" \
  "$ROOTFS/lib/firmware" \
  "$ROOTFS/lib/modules"
# Fedora 42+ merges /usr/local/sbin -> bin as a symlink; only mkdir if absent
[ -e "$ROOTFS/usr/local/sbin" ] || mkdir -p "$ROOTFS/usr/local/sbin"

# Copy files directly so distro symlinks (e.g. /usr/local/sbin -> bin on Fedora) are preserved!
cp -f "$REPO_DIR/overlay/common/etc/environment.d/"* "$ROOTFS/etc/environment.d/"
cp -f "$REPO_DIR/overlay/common/etc/profile.d/"* "$ROOTFS/etc/profile.d/"
cp -f "$REPO_DIR/overlay/common/etc/modprobe.d/"* "$ROOTFS/etc/modprobe.d/"
cp -f "$REPO_DIR/overlay/common/etc/udev/rules.d/"* "$ROOTFS/etc/udev/rules.d/"
cp -f "$REPO_DIR/overlay/common/etc/X11/xorg.conf.d/"* "$ROOTFS/etc/X11/xorg.conf.d/"
cp -f "$REPO_DIR/overlay/common/usr/local/sbin/"* "$ROOTFS/usr/local/sbin/"
cp -f "$REPO_DIR/overlay/common/usr/local/bin/"* "$ROOTFS/usr/local/bin/"
chmod 0755 "$ROOTFS/usr/local/sbin/"tanzanite-*.sh "$ROOTFS/usr/local/bin/tanzanite-powerkey.py" "$ROOTFS/etc/profile.d/tanzanite.sh"

# Hostname & hosts
HOSTNAME="tanzanite-${DISTRO}"
echo "$HOSTNAME" > "$ROOTFS/etc/hostname"
cat > "$ROOTFS/etc/hosts" <<EOF
127.0.0.1   localhost
127.0.1.1   $HOSTNAME
::1         localhost ip6-localhost ip6-loopback
EOF

# Allow SSH root login (password tanzanite) for easy USB-C RNDIS access
mkdir -p "$ROOTFS/etc/ssh/sshd_config.d"
cat > "$ROOTFS/etc/ssh/sshd_config.d/99-tanzanite.conf" <<'EOF'
PermitRootLogin yes
PasswordAuthentication yes
EOF

# Auto-detect init system: OpenRC (Alpine) vs systemd (Ubuntu/Debian/Arch/Fedora)
if [ -x "$ROOTFS/sbin/openrc" ] || [ -d "$ROOTFS/etc/runlevels" ]; then
  echo "[overlay] Detected OpenRC init system -> installing OpenRC services"
  mkdir -p "$ROOTFS/etc/init.d" "$ROOTFS/etc/runlevels/default" "$ROOTFS/etc/runlevels/boot"
  for svc in tanzanite-usb-rndis tanzanite-audio tanzanite-wifi tanzanite-cpufreq tanzanite-powerkey; do
    cp -f "$REPO_DIR/overlay/openrc/$svc" "$ROOTFS/etc/init.d/$svc"
    chmod 0755 "$ROOTFS/etc/init.d/$svc"
    ln -sf "/etc/init.d/$svc" "$ROOTFS/etc/runlevels/default/$svc"
  done
  [ -x "$ROOTFS/etc/init.d/sshd" ] && ln -sf /etc/init.d/sshd "$ROOTFS/etc/runlevels/default/sshd"
  [ -x "$ROOTFS/etc/init.d/networkmanager" ] && ln -sf /etc/init.d/networkmanager "$ROOTFS/etc/runlevels/default/networkmanager"
  [ -x "$ROOTFS/etc/init.d/dbus" ] && ln -sf /etc/init.d/dbus "$ROOTFS/etc/runlevels/default/dbus"
  [ -x "$ROOTFS/etc/init.d/elogind" ] && ln -sf /etc/init.d/elogind "$ROOTFS/etc/runlevels/default/elogind"
else
  echo "[overlay] Detected systemd init system -> installing systemd units"
  mkdir -p "$ROOTFS/etc/systemd/system/multi-user.target.wants" \
           "$ROOTFS/etc/systemd/logind.conf.d"
  cp -f "$REPO_DIR/overlay/systemd/logind-tanzanite-powerkey.conf" \
        "$ROOTFS/etc/systemd/logind.conf.d/tanzanite-powerkey.conf"
  for unit in tanzanite-usb-rndis.service tanzanite-audio.service tanzanite-wifi.service \
              tanzanite-cpufreq.service tanzanite-powerkey.service mtk-vcodec-load.service mtk-vpud.service; do
    cp -f "$REPO_DIR/overlay/systemd/$unit" "$ROOTFS/etc/systemd/system/$unit"
    ln -sf "/etc/systemd/system/$unit" "$ROOTFS/etc/systemd/system/multi-user.target.wants/$unit"
  done
fi

# Desktop-specific tweaks
if [ "$DESKTOP" = "kde" ]; then
  mkdir -p "$ROOTFS/etc/sddm.conf.d"
  cat > "$ROOTFS/etc/sddm.conf.d/10-tanzanite.conf" <<'EOF'
[General]
DisplayServer=wayland
GreeterEnvironment=KWIN_FORCE_SW_CURSOR=1,QT_WAYLAND_DISABLE_WINDOWDECORATION=0

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1
EOF
fi

if [ "$DESKTOP" = "xfce" ]; then
  mkdir -p "$ROOTFS/etc/lightdm/lightdm.conf.d"
  cat > "$ROOTFS/etc/lightdm/lightdm.conf.d/50-tanzanite.conf" <<'EOF'
[Seat:*]
user-session=xfce
autologin-user=tanzanite
autologin-user-timeout=0
EOF
fi

# Add mpv hardware acceleration config for tanzanite user if home exists
if [ -d "$ROOTFS/home/tanzanite" ]; then
  mkdir -p "$ROOTFS/home/tanzanite/.config/mpv"
  cat > "$ROOTFS/home/tanzanite/.config/mpv/mpv.conf" <<'EOF'
vo=gpu
gpu-context=wayland
vd=hevc_v4l2m2m,vp9_v4l2m2m,vp8_v4l2m2m,mpeg4_v4l2m2m,
EOF
  chroot "$ROOTFS" chown -R tanzanite:tanzanite /home/tanzanite/.config 2>/dev/null || true
fi

echo "[overlay] Tanzanite overlay complete!"
