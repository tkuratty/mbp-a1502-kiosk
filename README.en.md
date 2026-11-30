# mbp-a1502-kiosk

[日本語](README.md)

Turn an old MacBook Pro (A1502, 13-inch Retina, Late 2013 – Early 2015) into a fast, minimal and secure
appliance running only **Debian 13 (minimal) + labwc + Firefox ESR**.

- A thin client for Chrome Remote Desktop (e.g. to a Mac mini)
- Web browsing and YouTube (H.264 decoded on the GPU, so the fan stays quiet)
- Close the lid to sleep, open it and type your password to resume
- Security updates are installed automatically (unattended-upgrades); only official Debian packages are used
- Japanese input (fcitx5-mozc) is included

Why this instead of ChromeOS Flex: see [docs/background.md](docs/background.md) (Japanese).
The story behind it (Wi-Fi, Retina scaling, video decoding on Haswell, restoring tabs and more) is in this
article (Japanese): [Zenn](https://zenn.dev/ratty1234/articles/dd823d75d69711)

## What you get

| Part | Choice |
|---|---|
| OS | Debian 13 (trixie) stable, no desktop environment |
| Display | labwc (a small Wayland compositor that supports input methods) with no visible window decorations |
| Browser | Debian's `firefox-esr`. Firefox downloads the Widevine DRM module itself, so Prime Video and Netflix work |
| Input method | fcitx5 + Mozc (Japanese). Toggle with control + Space; harmless if you never use it |
| Audio | PipeWire |
| Video | VA-API decodes H.264 on the GPU (i965 on Haswell, iHD on Broadwell). A Firefox policy disables VP9 / AV1 so YouTube serves H.264 |
| Login | tty1 logs in automatically, labwc immediately shows a lock screen (swaylock) and starts Firefox behind it (restoring your last tabs; the home button opens Chrome Remote Desktop). Unlock with your password and Firefox is ready |
| Power | Lid closed: suspend. Power button (short press): Firefox is quit cleanly (tabs saved), then the machine powers off |
| Battery | control + option + B shows the battery level in the top-right corner (notifications by mako). Warnings at 20 % and 5 %, power off at 2 % |

Measured on a MacBookPro11,1: GRUB waits 0 s, the lock screen appears about 6 s after the kernel starts,
680 packages, 2.9 GB of disk, and about 400 MB of RAM for the system itself (Firefox comes on top).

## Supported models

| Model (identifier) | Wi-Fi | GPU | Status |
|---|---|---|---|
| MacBook Pro 13" Late 2013 / Mid 2014 (MacBookPro11,1) | BCM4360 (`wl`, installed by `install.sh`) | Haswell / Iris 5100 | **Tested** (Debian 13.8, November 2026) |
| MacBook Pro 13" Early 2015 (MacBookPro12,1) | BCM43602 (`brcmfmac`) | Broadwell / Iris 6100 | Untested (should work) |
| MacBook Air 2013 – 2017 (MacBookAir6,x / 7,x) | BCM4360 and others | Haswell / Broadwell | Untested (should work; use `SCALE=1`) |
| MacBook Pro 15" 2013 – 2015 | BCM4360 / BCM43602 | Some models have an NVIDIA / AMD GPU | Not supported yet (needs GPU changes) |

Find your model with `cat /sys/class/dmi/id/product_name` and the Wi-Fi chip with `lspci -nn | grep -i network`.
If you try another model, please send a
[hardware report](https://github.com/tkuratty/mbp-a1502-kiosk/issues/new?template=hardware-report.yml).

## Setup

### 1. Install Debian

1. Write the [Debian netinst ISO](https://www.debian.org/distrib/netinst) (amd64) to a USB stick.
   The ISO includes non-free firmware.
2. Hold **option** while powering on the MacBook and boot from the USB stick ("EFI Boot").
3. In the installer:
   - **Network**: the internal Wi-Fi may not work yet. Use a USB Ethernet adapter or USB tethering from a phone.
   - **Leave the root password empty**, so the user you create can use sudo.
   - **Software selection**: untick the desktop environment and GNOME; keep only "SSH server" and
     "standard system utilities".
   - Using the whole disk is fine (macOS will be erased).

### 2. Run the installer

Log in on the text console and run:

```bash
sudo apt install -y git
git clone https://github.com/tkuratty/mbp-a1502-kiosk.git
cd mbp-a1502-kiosk
sudo KEYBOARD=us ./install.sh   # leave out KEYBOARD=us on a Japanese (JIS) keyboard
sudo reboot
```

Options are passed as environment variables (for example `sudo KEYBOARD=us SCALE=2 ./install.sh`):

| Variable | Default | Meaning |
|---|---|---|
| `KEYBOARD` | `jp` | Keyboard layout: `jp` (JIS) or `us` |
| `SCALE` | `1.75` | Scale of the internal 2560×1600 display. 1.75 looks like 1463×914 (close to macOS "1440×900"); 2 looks like 1280×800 (the macOS default) |
| `AUTOLOGIN` | `0` | `1` skips the password at boot (only for a machine that never leaves home) |
| `BLUETOOTH` | `0` | `1` keeps Bluetooth (install `bluez` first) |

`install.sh` is idempotent: after `git pull`, run it again to apply changes.

### 3. After the first boot

- **Wi-Fi**: open a terminal with control + option + T and run `nmtui` → "Activate a connection".
- **YouTube**: right-click a video → "Stats for nerds". `avc1` in Codecs means H.264 decoded on the GPU.
  Because a Firefox policy is installed (`/etc/firefox/policies/policies.json`), Firefox says it is
  "managed by your organization"; nothing is managed remotely.
- **Prime Video / Netflix**: Firefox downloads Widevine the first time; wait a moment before playing.
- **GRUB password (recommended)**: `sudo ./tools/set-grub-password`, so nobody can edit the boot entry to skip the
  lock screen. Normal boots do not ask for it. GRUB treats the keyboard as US layout, so use letters and digits only.
- **Chrome Remote Desktop**: sign in to Google and pick the computer to connect to.

## Keyboard shortcuts

The MacBook's **control** and **option** keys are Linux's Ctrl and Alt.
**⌘ (command) is not used by this machine**, so ⌘ shortcuts reach the Mac during Chrome Remote Desktop.

| Key | Action |
|---|---|
| control + option + T | Open a terminal (foot); close it with `exit` |
| control + option + R | Restart Firefox |
| control + option + B | Show the battery level for 5 seconds |
| option + Tab | Switch between Firefox and the terminal |
| F1 / F2 | Screen brightness (never goes fully dark) |
| F5 / F6 | Keyboard backlight |
| F10 / F11 / F12 | Mute / volume down / volume up |
| fn + F11 | Firefox full screen (use this for Chrome Remote Desktop; Esc still reaches the Mac) |
| control + Space | Toggle Japanese input |
| Power button, short press | Shut down (Firefox saves its tabs first) |
| Power button, long press | Force power off (only if frozen) |
| Hold option at power on | Choose the boot disk |
| Hold Esc at power on, release it when the menu appears | Show the GRUB menu (with a GRUB password set, editing or other entries ask for user `admin` and that password) |
| control + option + fn + F2 / F1 | Switch to a text console (tty2) and back |

Firefox on Linux uses **control** where macOS uses ⌘ (control + C / V, control + L, control + T / W, and so on).

## Updates

Security updates (Debian and Firefox ESR) are installed daily. Recommended packages are not installed
automatically (`/etc/apt/apt.conf.d/90mbp-kiosk-no-recommends`), and downloaded `.deb` files are not kept.
To add a package together with its recommendations: `sudo apt install --install-recommends <package>`.

## Notes

- The login itself is automatic; the password is asked on the lock screen, and Firefox starts only after the
  lock is in place. Firefox therefore loads your tabs (and goes online) before you unlock.
  A wrong password costs about 3 seconds.
- SSH accepts keys only if `~/.ssh/authorized_keys` exists when `install.sh` runs; otherwise password login stays on.
- A firewall (nftables, `/etc/nftables.conf`) accepts only SSH from the local network.
- With a GRUB password (`tools/set-grub-password`), editing a boot entry (e.g. `init=/bin/bash`) and booting an older
  kernel require the password; the normal boot entry (`09_mbp_kiosk`) stays password-free.
- avahi-daemon, ModemManager and Bluetooth are removed.
- In Chrome Remote Desktop, do **not** choose "don't ask for a PIN on this device", or anyone who opens the
  laptop can reach your Mac.
- The disk is not encrypted. If the laptop is lost, sign it out from your Google account's device list.
- Battery warnings appear in the top-right corner at 20 % (yellow) and 5 % (red); the 5 % one stays until you click it or
  plug in the power adapter. They also show over full-screen Firefox but never take keyboard focus, so typing in
  Chrome Remote Desktop is not interrupted. For details (wear, charge cycles) run
  `upower -i /org/freedesktop/UPower/devices/battery_BAT0`; do not trust `/sys/class/power_supply/BAT0/capacity`,
  which on a MacBookPro11,1 is relative to the design capacity and reads low on a worn battery.
- Troubleshooting (Japanese): [docs/troubleshooting.md](docs/troubleshooting.md).

## License

[MIT](LICENSE)
