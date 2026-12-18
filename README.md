# rhea — NixOS configuration

NixOS 25.11 flakes-based system configuration for host **rhea**.

**Stack:** disko (GPT + ext4, unencrypted) · AMD CPU · NVIDIA RTX 4080 Super (open kernel module, Wayland) · KDE Plasma 6 or COSMIC (one switch) · lanzaboote Secure Boot · nix-flatpak · Home Manager

---

## Repository layout

```
flake.nix                       # All inputs + nixosConfigurations.rhea
hosts/
  rhea/
    default.nix                 # rhea's system config: turns on the modules it uses
    hardware-configuration.nix  # Kernel modules / CPU only (filesystems come from disko)
    disko.nix                   # Disk layout of the Patriot NVMe (ESP + ext4 root)
modules/
  nixos/                        # Shared; each feature is off until a host enables it
    default.nix                 # Imports every module below
    nvidia.nix                  # NVIDIA, open module, Wayland vars (hardware.nvidia-custom.enable)
    secure-boot.nix             # Lanzaboote replaces systemd-boot (boot.secure-boot.enable)
    printer-scanner.nix         # CUPS, Epson drivers, scanning (services.printer-scanner.enable)
    sops.nix                    # Age key + passwords; personal secrets (secrets.personal.enable)
    never-sleep.nix             # No suspend/hibernate at all (services.never-sleep.enable)
    kde.nix                     # KDE Plasma 6 + Plasma Login Manager (services.kde.enable)
    cosmic.nix                  # COSMIC + COSMIC Greeter (services.cosmic.enable)
    …                           # docker, steam, woeusb, xray
  home-manager/                 # Shared Home Manager modules (desktop ones follow the options above)
home-manager/
  home.nix                      # iztiev user: packages, Firefox, git, bash
overlays/default.nix            # Custom nixpkgs overlays (empty stub)
pkgs/default.nix                # Custom derivations (empty stub)
```

---

## Fresh installation (dual-boot with Windows on a separate SSD)

| Disk | Model | Role |
|---|---|---|
| NixOS | Patriot P400L 4TB | **wiped** and reinstalled |
| Windows 11 | Samsung SSD 980 1TB | left alone: own ESP, boots natively |

The disk layout is declared in `hosts/rhea/disko.nix` (GPT: 2G ESP + ext4 root, no encryption). disko
partitions the disk at install time and generates `fileSystems` for the running system, so there's
nothing to hand-edit in `hardware-configuration.nix`.

### 0. Before leaving Windows

- **Back up the Patriot (D: "Data").** The whole disk gets wiped.
- BitLocker on C: must be off or suspended, because the key change in step 6 would trigger recovery.
  Check with `manage-bde -status C:` (admin). To suspend: `manage-bde -protectors -disable C: -RebootCount 0`,
  then resume afterwards with `manage-bde -protectors -enable C:`.
- Have the **age secret key** for sops (`AGE-SECRET-KEY-1…`) at hand (password manager / USB).
  Without it there is no login: `users.mutableUsers = false` and the password comes from sops.
- Flash the NixOS **minimal ISO** (unstable or 25.11, x86_64) to a USB stick (Rufus, dd mode).

### 1. Firmware: put Secure Boot into Setup Mode

Board: **Gigabyte X870 GAMING X WIFI7**, AMI firmware, BIOS **F11** (Secure Boot is currently on,
with the factory Microsoft keys). Do this **after** the Windows reset, right before booting the USB stick.

> Want a newer BIOS? Flash it (Q-Flash) **now**, before this step. A BIOS update restores the factory keys
> and wipes your enrolled ones. After the install, that means redoing this step and step 6.

1. Plug in the NixOS USB stick. Reboot and press **DEL** repeatedly to enter the BIOS.
2. If you see the simplified *Easy Mode* screen, press **F2** to switch to *Advanced Mode*.
3. **Boot** tab → check that **CSM Support** is *Disabled* (it must be for Secure Boot; it already is if Windows boots with Secure Boot on).
4. **Boot** tab → **Secure Boot** (submenu):
   1. Leave **Secure Boot** = *Enabled*.
   2. Set **Secure Boot Mode** = *Custom*. This reveals the key options.
   3. Choose **Reset To Setup Mode** (AMI's "delete all Secure Boot variables") → confirm **Yes**.
      If it then asks "Reset without saving?", answer **No**. The keys are already erased; you save with F10 below.
      Do **not** choose *Restore Factory Keys*.
   4. Check the screen: **System Mode** = *Setup*, and the status reads *Not Active*. That is expected:
      with no Platform Key the firmware checks nothing, so the unsigned installer boots.
5. **F10** → Save & Exit → Yes.
6. While it reboots, press **F12** (boot menu) and pick **UEFI: \<your USB stick\>**. Do not pick the entry without "UEFI:".

Menu wording may shift slightly between BIOS versions. Look for "Reset To Setup Mode" or "Delete All Secure Boot Variables"
under Boot → Secure Boot (Key Management). Nothing else in the firmware needs to change for the rest of the install.

### Automated: `install.sh` (does steps 2–5 for you)

After booting the ISO:

```bash
sudo -i
nmtui                                  # connect to WiFi
bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)
```

`iztiev.dev/nixos/install.sh` redirects to the script on GitHub. If it's unreachable, use
`https://raw.githubusercontent.com/iztiev/nixos/main/install.sh` directly.

The script clones the repo and checks both disk names against the hardware. It refuses to continue if
either is missing, if both point at the same device, or if the Windows disk has no EFI partition. It then
asks you to type the age key (shown as you type, so you can check it) and **verifies that it decrypts `secrets.yaml` before anything is wiped**. Type `WIPE`
to run disko. It copies the repo, the key and the WiFi connection into `/mnt`, then runs `nixos-install`.
Continue with step 6 after rebooting.

The manual steps below do the same thing, for when you need to intervene.

### 2. Network, repo, check disk names

```bash
sudo -i
nmtui                                  # Activate a connection → your 5 GHz network
# if nmtui is missing on your ISO: wpa_passphrase "SSID" "PASSWORD" > /etc/wpa_supplicant.conf && systemctl restart wpa_supplicant
ping -c3 nixos.org
nix-shell -p git                       # git isn't on the minimal ISO
git clone https://github.com/iztiev/nixos /tmp/nixos

ls -l /dev/disk/by-id/ | grep -e Patriot -e eui.002538db31a00ce3
```

Both of these must exist, and point at different disks:

| Path | Must be | Used by |
|---|---|---|
| `nvme-Patriot_P400L_4000GB_P400LDDBA25050890007` | the **4TB Patriot** (gets wiped) | `hosts/rhea/disko.nix` |
| `nvme-eui.002538db31a00ce3` | the **1TB Samsung** (Windows) | `WIN_DISK` in `install.sh` (kept, never wiped) |

If a name differs, fix it in `/tmp/nixos` before continuing. **Never run disko until the Patriot path is right.**
NVMe numbering (`nvme0n1`/`nvme1n1`) can swap between boots, so only the by-id names are reliable.

### 3. Partition, format and mount with disko

```bash
nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --flake /tmp/nixos#rhea
```

It asks for confirmation before wiping. Result: ESP on `/mnt/boot`, ext4 root on `/mnt`.

### 4. Repo and sops key into the new system

```bash
mkdir -p /mnt/home/iztiev /mnt/var/lib/sops-nix
cp -a /tmp/nixos /mnt/home/iztiev/nixos
nix-shell -p git --run "git -C /mnt/home/iztiev/nixos remote set-url origin git@github.com:iztiev/nixos.git"   # push over SSH later

# Carry the WiFi connection over, so the new system is online at first boot
# (NetworkManager keyfiles work the same with the iwd backend used by the config)
mkdir -p /mnt/etc/NetworkManager/system-connections
cp /etc/NetworkManager/system-connections/*.nmconnection /mnt/etc/NetworkManager/system-connections/
chmod 600 /mnt/etc/NetworkManager/system-connections/*

cat > /mnt/var/lib/sops-nix/key.txt    # paste AGE-SECRET-KEY-1…, then Ctrl-D
chmod 600 /mnt/var/lib/sops-nix/key.txt
```

**Check the key before installing.** A wrong key means no login: root is locked and your password comes from sops.

```bash
nix-shell -p sops --run 'SOPS_AGE_KEY_FILE=/mnt/var/lib/sops-nix/key.txt sops -d --extract "[\"iztiev-password\"]" /tmp/nixos/secrets.yaml >/dev/null && echo KEY OK'
```

It must print `KEY OK`. If it doesn't, re-paste the key (watch for a missing `AGE-SECRET-KEY-1` prefix or trailing characters).

### 5. Install

```bash
nixos-install --flake /mnt/home/iztiev/nixos#rhea --no-root-passwd
reboot          # pull the USB stick
```

`--no-root-passwd`: root stays locked. Use `sudo` as `iztiev`, whose password comes from sops.
`~/nixos` is copied in as root; an activation script in the config gives it to `iztiev` (already during the install, then at every boot and switch).
If `flake.lock` was missing an input (e.g. `disko`), Nix adds it during the build. Commit the updated lock afterwards.

### 6. First boot: Secure Boot happens automatically

Lanzaboote (`modules/nixos/secure-boot.nix`) handles it:

1. **Boot 1:** the unsigned boot entries start (Setup Mode). `generate-sb-keys` creates keys in `/var/lib/sbctl`,
   `prepare-sb-auto-enroll` writes `PK/KEK/db.auth` (with Microsoft keys) to `/boot/loader/keys/auto`,
   re-signs everything and **reboots automatically**.
2. **Boot 2:** systemd-boot enrolls the keys into the firmware and Secure Boot is now enforcing.

Verify:

```bash
sbctl status      # Setup Mode: Disabled, Secure Boot: Enabled, Vendor Keys: microsoft
sbctl verify      # all files signed
bootctl status
```

Windows is not listed in the systemd-boot menu by design. Boot it from the firmware boot menu (F12 on this
Gigabyte board) → *Windows Boot Manager*. Pick it once to confirm it still boots: it is signed by Microsoft,
whose keys were enrolled.

> Back up `/var/lib/sbctl` (e.g. into your password manager / sops). With it, a future reinstall can
> restore the same keys and skip the firmware reset.

### Troubleshooting

- **No login / wrong password:** the age key was missing or wrong. Boot an older generation or the ISO,
  fix `/var/lib/sops-nix/key.txt`, rebuild.
- **Keys never enrolled** (`sbctl status` shows Setup Mode: Enabled + Secure Boot: Disabled after two boots):
  firmware wasn't in Setup Mode. Redo step 1 (Boot → Secure Boot → Reset To Setup Mode) and reboot; systemd-boot enrolls on that boot.
- **Keys gone after a BIOS update:** Q-Flash restores the factory keys. NixOS won't boot with Secure Boot on (unknown signature).
  Redo step 1 and reboot; the keys in `/var/lib/sbctl` are enrolled again automatically.
- **Black screen / no POST after enrollment:** Microsoft keys missing for the GPU option ROM. Clear CMOS to recover
  (CLR_CMOS jumper/button on the board, see the manual). `includeMicrosoftKeys` must stay `true`.
- **No WiFi after first boot:** the connection wasn't copied in step 4 (e.g. you used `wpa_supplicant`). Run `nmtui` once.
  If you add WiFi from the desktop applet, make it available to all users with the password stored system-wide, so it connects
  before login (SSH/Tailscale), not only after your session starts.
- **Booting Windows:** use the firmware boot menu (F12 on this Gigabyte board) → *Windows Boot Manager*. NixOS
  deliberately adds no Windows entry to systemd-boot; Windows boots from its own ESP on the Samsung.

---

## Switching desktop (KDE ↔ COSMIC)

In `hosts/rhea/default.nix`, enable exactly one (an assertion stops you from enabling both):

```nix
services.kde.enable = false;
services.cosmic.enable = true;
```

Then `rebuild` and reboot. Everything KDE-specific is gated on `services.kde.enable`:
Plasma, the login manager, the KDE portal, the KWin NVIDIA workaround, and the plasma-manager settings
(theme, keyboard/mouse, panel, Konsole, display layout). With KDE off, none of it is installed.
COSMIC settings (keyboard `us`/`ru` with Alt+Shift, mouse, display, dock) are set once in COSMIC Settings.

---

## Daily workflow

```bash
# Rebuild and activate
rebuild
# (alias for: sudo nixos-rebuild switch --flake ~/nixos#rhea)

# Update all flake inputs
update
# (alias for: nix flake update --flake ~/nixos)
# Then rebuild to apply

# Test a config change without making it permanent across reboots
sudo nixos-rebuild test --flake ~/nixos#rhea

# Roll back to the previous generation
sudo nixos-rebuild switch --flake ~/nixos#rhea --rollback

# List all generations
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

---

## Verifying the stack

```bash
nvidia-smi                    # NVIDIA driver loaded
echo $XDG_SESSION_TYPE        # wayland
sudo bootctl status           # Secure Boot: enabled
lsblk -f                      # nvme ESP (vfat) + root (ext4)
flatpak list                  # Bitwarden, Slack, Telegram Desktop
fc-list | grep Izosevka       # Izosevka font present
claude --version              # Claude Code available
```

---

## What's installed

### System (all users)

| Component | Detail |
|---|---|
| Bootloader | lanzaboote (Secure Boot, signed EFI per generation) |
| Disk | disko: GPT, 2G ESP + ext4 root on Patriot NVMe (no encryption) |
| CPU | AMD (KVM + microcode updates) |
| GPU | NVIDIA RTX 4080 Super, open kernel module |
| Desktop | KDE Plasma 6 or COSMIC (Wayland), chosen in `configuration.nix` |
| Display manager | Plasma Login Manager (KDE) or COSMIC Greeter (COSMIC) |
| Audio | PipeWire (ALSA + PulseAudio compat + 32-bit) |
| Flatpak apps | Bitwarden, Slack, Telegram Desktop |
| Font | Izosevka |
| Utilities | vim, git, wget, curl, sbctl, nvidia-vaapi-driver |

### User — iztiev (Home Manager)

| Category | Packages |
|---|---|
| Browsers | Firefox (uBlock Origin + Stylus), Chromium |
| Development | Zed |
| AI | Claude Code (via `nix-claude-code` overlay) |
| Utilities | htop, ripgrep, fd, unzip |
| Shell | Bash + completion, `rebuild` / `update` aliases |
