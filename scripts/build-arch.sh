#!/usr/bin/env bash
set -euo pipefail
ROOTFS="${1:?}"
DESKTOP="${2:-xfce}"

mkdir -p "$ROOTFS"
echo "[arch] Downloading Arch Linux ARM64 base tarball..."
curl -fSL "http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz" -o /tmp/alarm-aarch64.tar.gz
bsdtar -xpf /tmp/alarm-aarch64.tar.gz -C "$ROOTFS"
rm -f /tmp/alarm-aarch64.tar.gz

# Disable CheckSpace inside chroot and bind-mount ROOTFS so pacman sees the mountpoint
sed -i 's/^CheckSpace/#CheckSpace/' "$ROOTFS/etc/pacman.conf"
mount --bind "$ROOTFS" "$ROOTFS"

# Prepare chroot mounts & DNS
rm -f "$ROOTFS/etc/resolv.conf"
cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
mount --bind /dev "$ROOTFS/dev"
mount --bind /dev/pts "$ROOTFS/dev/pts"
mount -t proc proc "$ROOTFS/proc"
mount -t sysfs sysfs "$ROOTFS/sys"

cleanup() {
  umount -lf "$ROOTFS/dev/pts" "$ROOTFS/dev" "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS" 2>/dev/null || true
}
trap cleanup EXIT

chroot "$ROOTFS" /bin/bash -euxo pipefail <<CHROOT
pacman-key --init
pacman-key --populate archlinuxarm
# Remove stock ALARM kernel & bulky desktop GPU firmwares (AMD/Nvidia/Intel) unused on MT6789
pacman -Rdd --noconfirm linux-aarch64 linux-firmware 2>/dev/null || pacman -Rdd --noconfirm linux-aarch64 2>/dev/null || true
pacman -Syu --noconfirm

pacman -S --noconfirm --needed \
  base-devel sudo openssh networkmanager python alsa-utils pipewire pipewire-alsa pipewire-pulse wireplumber \
  mesa vulkan-panfrost fastfetch nano vim git curl iproute2 iputils htop ttf-dejavu noto-fonts

case "$DESKTOP" in
  xfce)
    pacman -S --noconfirm --needed \
      xorg-server xorg-xinit xf86-input-libinput xfce4 xfce4-goodies lightdm lightdm-gtk-greeter \
      network-manager-applet pavucontrol mpv firefox
    systemctl enable lightdm.service
    ;;
  kde)
    pacman -S --noconfirm --needed \
      plasma-desktop plasma-nm plasma-pa kscreen konsole dolphin sddm sddm-kcm mpv firefox
    systemctl enable sddm.service
    ;;
  gnome)
    pacman -S --noconfirm --needed \
      gnome-shell gnome-control-center gnome-terminal nautilus gdm mpv firefox
    systemctl enable gdm.service
    ;;
  hyprland)
    pacman -S --noconfirm --needed \
      hyprland waybar kitty wofi sddm xdg-desktop-portal-hyprland mpv
    systemctl enable sddm.service
    ;;
  minimal)
    ;;
  *)
    echo "Unknown desktop: $DESKTOP" >&2; exit 1
    ;;
esac

# Create tanzanite user & enable sudo
userdel -r alarm 2>/dev/null || true
id -u tanzanite >/dev/null 2>&1 || useradd -m -G wheel,video,audio,input,render -s /bin/bash tanzanite
echo "tanzanite:tanzanite" | chpasswd
echo "root:tanzanite" | chpasswd
echo "%wheel ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/tanzanite
chmod 0440 /etc/sudoers.d/tanzanite

# Locale & services
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf

systemctl enable NetworkManager.service sshd.service
pacman -Scc --noconfirm
CHROOT
