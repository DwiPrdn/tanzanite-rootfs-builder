#!/usr/bin/env bash
set -euo pipefail
ROOTFS="${1:?}"
DESKTOP="${2:-kde}"
FEDORA_VER="${3:-42}"

mkdir -p "$ROOTFS"
echo "[fedora] Exporting official quay.io/fedora/fedora:${FEDORA_VER} ARM64 container..."
docker pull --platform linux/arm64 "quay.io/fedora/fedora:${FEDORA_VER}"
CID=$(docker create --platform linux/arm64 "quay.io/fedora/fedora:${FEDORA_VER}" /bin/true)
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

chroot "$ROOTFS" /bin/bash -euxo pipefail <<CHROOT
dnf -y install --setopt=install_weak_deps=False \
  systemd systemd-udev systemd-resolved dbus-broker passwd shadow-utils sudo \
  openssh-server NetworkManager NetworkManager-wifi wpa_supplicant \
  python3 alsa-utils pipewire pipewire-alsa pipewire-pulseaudio wireplumber \
  mesa-dri-drivers mesa-vulkan-drivers mesa-libEGL mesa-libGL \
  fastfetch nano vim-minimal iproute iputils procps-ng kmod util-linux \
  dejavu-sans-fonts google-noto-sans-fonts

case "$DESKTOP" in
  kde)
    dnf -y install --setopt=install_weak_deps=False \
      plasma-desktop plasma-nm plasma-pa kwin-wayland kscreen powerdevil \
      konsole dolphin sddm sddm-wayland-plasma breeze-icon-theme plasma-breeze \
      xdg-desktop-portal-kde firefox
    systemctl enable sddm.service
    systemctl set-default graphical.target
    ;;
  xfce)
    dnf -y install --setopt=install_weak_deps=False \
      xorg-x11-server-Xorg xorg-x11-drv-libinput xfce4-session xfce4-panel \
      xfwm4 xfdesktop xfce4-terminal thunar xfce4-settings lightdm lightdm-gtk \
      network-manager-applet pavucontrol firefox
    systemctl enable lightdm.service
    systemctl set-default graphical.target
    ;;
  gnome)
    dnf -y install --setopt=install_weak_deps=False \
      gnome-shell gnome-session gnome-terminal nautilus gnome-control-center gdm firefox
    systemctl enable gdm.service
    systemctl set-default graphical.target
    ;;
  hyprland)
    dnf -y install --setopt=install_weak_deps=False \
      hyprland waybar kitty wofi sddm sddm-wayland-generic || true
    systemctl enable sddm.service || true
    systemctl set-default graphical.target
    ;;
  minimal)
    systemctl set-default multi-user.target
    ;;
  *)
    echo "Unknown desktop: $DESKTOP" >&2; exit 1
    ;;
esac

# Create tanzanite user & enable wheel sudo
groupadd -f render
id -u tanzanite >/dev/null 2>&1 || useradd -m -G wheel,video,audio,input,render -s /bin/bash tanzanite
echo "tanzanite:tanzanite" | chpasswd
echo "root:tanzanite" | chpasswd
echo "%wheel ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/tanzanite
chmod 0440 /etc/sudoers.d/tanzanite

# Disable SELinux (custom Linux 6.12 kernel runs without Android/Fedora SELinux policy)
mkdir -p /etc/selinux
cat > /etc/selinux/config <<SEEOF
SELINUX=disabled
SELINUXTYPE=targeted
SEEOF

systemctl enable NetworkManager.service sshd.service
dnf -y clean all
CHROOT
