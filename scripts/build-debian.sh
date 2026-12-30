#!/usr/bin/env bash
set -euo pipefail
ROOTFS="${1:?}"
DESKTOP="${2:-xfce}"
SUITE="${3:-trixie}"

mkdir -p "$ROOTFS"
echo "[debian] Bootstrapping Debian ${SUITE} ARM64..."
debootstrap --arch=arm64 "$SUITE" "$ROOTFS" http://deb.debian.org/debian

cat > "$ROOTFS/etc/apt/sources.list" <<EOF
deb http://deb.debian.org/debian ${SUITE} main contrib non-free non-free-firmware
EOF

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

chroot "$ROOTFS" /bin/bash -euxo pipefail <<CHROOT
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  systemd-sysv udev sudo openssh-server network-manager wpasupplicant \
  python3 alsa-utils pipewire pipewire-pulse wireplumber \
  libgl1-mesa-dri mesa-vulkan-drivers iproute2 iputils-ping nano curl ca-certificates kmod \
  fastfetch fonts-dejavu-core locales

case "$DESKTOP" in
  xfce)
    apt-get install -y --no-install-recommends xorg xfce4 xfce4-goodies lightdm lightdm-gtk-greeter network-manager-gnome pavucontrol mpv firefox-esr
    systemctl enable lightdm
    ;;
  kde)
    apt-get install -y --no-install-recommends kde-plasma-desktop sddm konsole dolphin mpv firefox-esr
    systemctl enable sddm
    ;;
  gnome)
    apt-get install -y --no-install-recommends gnome-core gdm3 mpv firefox-esr
    systemctl enable gdm3
    ;;
  minimal)
    ;;
esac

sed -i 's/^# en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
groupadd -f render
id -u tanzanite >/dev/null 2>&1 || useradd -m -G sudo,video,audio,input,render,netdev -s /bin/bash tanzanite
echo "tanzanite:tanzanite" | chpasswd
echo "root:tanzanite" | chpasswd
echo "tanzanite ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/tanzanite
chmod 0440 /etc/sudoers.d/tanzanite

systemctl enable NetworkManager ssh
apt-get clean
rm -rf /var/lib/apt/lists/*
CHROOT
