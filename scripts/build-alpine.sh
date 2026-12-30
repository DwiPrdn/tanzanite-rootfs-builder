#!/usr/bin/env bash
set -euo pipefail
ROOTFS="${1:?}"
DESKTOP="${2:-xfce}"

mkdir -p "$ROOTFS"
echo "[alpine] Exporting official alpine:latest ARM64 container (OpenRC)..."
docker pull --platform linux/arm64 alpine:latest
CID=$(docker create --platform linux/arm64 alpine:latest /bin/true)
docker export "$CID" | tar -xpf - -C "$ROOTFS"
docker rm -f "$CID" >/dev/null
rm -f "$ROOTFS/.dockerenv"

rm -f "$ROOTFS/etc/resolv.conf"
cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
mount --bind /dev "$ROOTFS/dev"
mount --bind /dev/pts "$ROOTFS/dev/pts"
mount -t proc proc "$ROOTFS/proc"
mount -t sysfs sysfs "$ROOTFS/sys"

cleanup() {
  umount -lf "$ROOTFS/dev/pts" "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" 2>/dev/null || true
}
trap cleanup EXIT

chroot "$ROOTFS" /bin/sh -eux <<CHROOT
cat > /etc/apk/repositories <<REPO
https://dl-cdn.alpinelinux.org/alpine/latest-stable/main
https://dl-cdn.alpinelinux.org/alpine/latest-stable/community
REPO

apk update
apk add --no-cache \
  alpine-base openrc eudev dbus elogind polkit-elogind shadow sudo bash \
  openssh networkmanager wpa_supplicant python3 alsa-utils pipewire wireplumber \
  mesa-dri-gallium mesa-egl mesa-gl mesa-vulkan-panfrost fastfetch nano curl iproute2 kmod \
  font-dejavu

case "$DESKTOP" in
  xfce)
    apk add --no-cache xorg-server xf86-input-libinput xf86-video-fbdev xfce4 xfce4-terminal lightdm lightdm-gtk-greeter pavucontrol
    rc-update add lightdm default
    ;;
  hyprland)
    apk add --no-cache hyprland waybar foot wofi
    ;;
  minimal)
    ;;
esac

# Create tanzanite user & sudo
addgroup -S render 2>/dev/null || true
id -u tanzanite >/dev/null 2>&1 || adduser -D -s /bin/bash tanzanite
for g in wheel video audio input render netdev; do
  addgroup tanzanite "$g" 2>/dev/null || true
done
echo "tanzanite:tanzanite" | chpasswd
echo "root:tanzanite" | chpasswd
echo "%wheel ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/tanzanite
chmod 0440 /etc/sudoers.d/tanzanite

# Core OpenRC runlevels (Tanzanite OpenRC services are added by install-overlay.sh)
rc-update add devfs sysinit
rc-update add dmesg sysinit
rc-update add udev sysinit
rc-update add udev-trigger sysinit
rc-update add hwclock boot
rc-update add modules boot
rc-update add sysctl boot
rc-update add hostname boot
rc-update add bootmisc boot
rc-update add dbus default
rc-update add elogind default
rc-update add sshd default
rc-update add networkmanager default
CHROOT
