# Tanzanite Multi-Distro ARM64 Rootfs Builder

Automated, native ARM64 rootfs builder for **Redmi Note 14 4G (`tanzanite` / MediaTek MT6789 Helio G99-Ultra)** running the native Linux 6.12 kernel from [`DwiPrdn/tanzanite-linux-kernel`](https://github.com/DwiPrdn/tanzanite-linux-kernel).

Build bootable **Arch Linux, Fedora, Ubuntu, Debian, or Alpine Linux** desktop rootfs images natively on GitHub Actions (`ubuntu-24.04-arm`) with automatic init-system adaptation (**systemd** for Arch/Fedora/Ubuntu/Debian, **OpenRC** for Alpine Linux).

## Supported Distributions & Desktops

| Distribution | Init System (Auto) | Desktop Choices |
| :--- | :--- | :--- |
| **Arch Linux ARM64** | `systemd` | `xfce`, `kde`, `gnome`, `hyprland`, `minimal` |
| **Fedora ARM64** | `systemd` | `kde`, `xfce`, `gnome`, `hyprland`, `minimal` |
| **Ubuntu ARM64** (26.04 / 24.04) | `systemd` | `gnome`, `kde`, `xfce`, `hyprland`, `minimal` |
| **Debian ARM64** (Trixie / Sid) | `systemd` | `xfce`, `kde`, `gnome`, `minimal` |
| **Alpine Linux ARM64** | `OpenRC` | `xfce`, `hyprland`, `minimal` |

## What the Tanzanite Hardware Overlay Configures Automatically

All device daemons are automatically installed and enabled for whichever init system the chosen distro uses (`systemd` or `OpenRC`):

- **USB-C RNDIS Networking (`10.15.19.82/24`) + OpenSSH**: Plug into any PC and SSH immediately (`ssh tanzanite@10.15.19.82`, default password `tanzanite`; `root` password `tanzanite`).
- **GPU & Cursor Fixes (Mali-G57 MC2 / Panfrost + PanVK)**:
  - Enables software cursor fallback (`KWIN_FORCE_SW_CURSOR=1`, `WLR_NO_HARDWARE_CURSORS=1`, `MUTTER_DEBUG_DISABLE_HW_CURSORS=1`, and Xorg `SWcursor` + `glamor`) so the mouse pointer is always visible on MT6789 `mediatek-drm`.
  - Sets `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1` for Mali-G57 Vulkan (`PanVK`).
- **Stereo Speaker ALSA Gain Fix**: Automatically restores MT6366 `Lineout=18`, `Handset=18`, `Headset=18`, and `ADDA_DL_GAIN=65535` on every boot so both speakers play at full volume.
- **AMOLED Power-Key Screen Toggle**: Short-pressing the Power button toggles the AMOLED panel pure black (`lcd-backlight = 0`) and back on without triggering a shutdown popup, preventing burn-in.
- **CPUFreq Unlock**: Unlocks dynamic scaling (`policy0` + `policy6`) on boot.
- **Wi-Fi / Bluetooth & VCODEC Hooks (Zero Proprietary Blobs Included)**:
  - This repository contains **only open-source scripts and configuration files**. No proprietary Xiaomi/MediaTek firmware blobs are committed.
  - `tanzanite-wifi` and `mtk-vpud` cleanly activate automatically once you copy `/lib/firmware` (and optional `/opt/mtk-vcu`) from your own device's vendor partition or existing Linux rootfs.

## Building via GitHub Actions

1. Open the **Actions** tab -> **Build Tanzanite Linux Rootfs** -> **Run workflow**.
2. Pick your **Distro** (`arch`, `fedora`, `ubuntu`, `debian`, `alpine`) and **Desktop** (`xfce`, `kde`, `gnome`, `hyprland`, `minimal`).
3. Download the generated `.tar.zst` rootfs artifact.

## Installing to MicroSD (`/dev/mmcblk0p2`) for Vol+ Dualboot

With [`tanzanite-linux-kernel`](https://github.com/DwiPrdn/tanzanite-linux-kernel) (`6.12.30-1-generic-aarch64`+), holding **Volume Up** at boot automatically boots MicroSD `/dev/mmcblk0p2` while normal boot launches your daily UFS `/dev/sdc77` OS:

```bash
# On the device (from your UFS Linux) or on a Linux PC:
sudo mkfs.ext4 -L TANZANITE_SD /dev/mmcblk0p2
sudo mkdir -p /mnt/sd
sudo mount /dev/mmcblk0p2 /mnt/sd
sudo tar --zstd --numeric-owner -xpf tanzanite-arch-xfce-arm64.tar.zst -C /mnt/sd

# Copy your kernel modules & device firmware from your existing UFS installation:
sudo cp -a /lib/modules/$(uname -r) /mnt/sd/lib/modules/
sudo cp -a /lib/firmware/* /mnt/sd/lib/firmware/ 2>/dev/null || true
sync && sudo umount /mnt/sd
```

Reboot and **hold Volume Up** to boot straight into your new distro!
