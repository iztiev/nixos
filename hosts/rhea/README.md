# rhea: install guide

AMD + NVIDIA RTX 4080 Super desktop (Gigabyte X870 GAMING X WIFI7), NixOS next to Windows 11 on a
separate SSD, Lanzaboote Secure Boot. Its config is `hosts/rhea/default.nix`; the rest of the fleet is
described in the [main README](../../README.md).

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
- Have the sops **admin age key** (`AGE-SECRET-KEY-1…`) at hand (Bitwarden, which the installer ISO
  has). The install needs it to re-encrypt the secrets for the new machine's host key. Without
  that there is no login: `users.mutableUsers = false` and the password comes from sops.
- Write the fleet's **amd64 installer ISO** to a USB stick: `nixos-fleet-amd64-26.11.iso` and its
  `.sha256` from Seafile's "Installers" library (check, then `dd`, or Rufus in dd mode; see
  [Installer ISOs](../../README.md#installer-isos)). Any NixOS ISO works too; the fleet one already has
  git, sops and Bitwarden.

### 1. Firmware: put Secure Boot into Setup Mode

Board: **Gigabyte X870 GAMING X WIFI7**, AMI firmware, BIOS **F11** (Secure Boot is currently on,
with the factory Microsoft keys). Do this **after** the Windows reset, right before booting the USB stick.

> Want a newer BIOS? Flash it (Q-Flash) **now**, before this step. A BIOS update restores the factory keys
> and wipes your enrolled ones. After the install, that means redoing this step and step 6.

1. Plug in the installer USB stick. Reboot and press **DEL** repeatedly to enter the BIOS.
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

The ISO starts a COSMIC desktop, logged in. Connect to Wi-Fi (the panel, or `nmtui` in a terminal), then
click **Install fleet machine** (panel or desktop); in a terminal, `fleet-install` does the same. When it
asks for the admin key, copy it from Bitwarden and paste with **Ctrl+Shift+V**.

`fleet-install` runs `bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)` as root (that URL
redirects to the script on GitHub); from another NixOS ISO, run that line yourself after `sudo -i`. If
`iztiev.dev` is unreachable, use `https://raw.githubusercontent.com/iztiev/nixos/main/install.sh` directly.

The script clones the repo and asks which machine to install (answer `rhea`). It checks the disk from
`hosts/<machine>/disko.nix` against the hardware, or asks for it if that file still has a placeholder. For rhea
it also checks the Windows disk, and refuses to continue if either is missing, if both point at the same
device, or if the Windows disk has no EFI partition. It then
asks you to type the admin age key (shown as you type, so you can check it) and **verifies that it decrypts the secrets before anything is wiped**. Type `WIPE`
to run disko. It uses the GitHub SSH key from the secrets for private flake inputs (none right now),
for this run only. It copies the repo and the WiFi connection into `/mnt`, generates
`hardware-configuration.nix` if the machine's is still a placeholder, creates the new system's SSH host key,
makes it a recipient in `.sops.yaml` and re-encrypts `secrets/` with the admin key, checks that the host key
alone decrypts them, then runs `nixos-install`. The admin key is not copied to the new system.
Continue with step 6 after rebooting.

**Host key:** the script puts back rhea's SSH host key from `secrets/hostkeys/rhea.yaml`, so the
secrets and the other machines' trust stay as they are and a reinstall changes nothing in the repo.
Without a stored key it makes a new one, stores it, and updates `.sops.yaml`, the secrets and
`keys/hosts/rhea.pub`; then, after the first boot, commit and push from `~/nixos` (the script lists
the files) and rebuild the other machines.

The manual steps below do the same thing, for when you need to intervene.

### 2. Network, repo, check disk names

```bash
sudo -i
nmtui                                  # Activate a connection → your 5 GHz network
# if nmtui is missing on your ISO: wpa_passphrase "SSID" "PASSWORD" > /etc/wpa_supplicant.conf && systemctl restart wpa_supplicant
ping -c3 nixos.org
nix-shell -p git                       # only on an ISO without git (the fleet ISO has it)
git clone https://github.com/iztiev/nixos /tmp/nixos

ls -l /dev/disk/by-id/ | grep -e Patriot -e eui.002538db31a00ce3
```

Both of these must exist, and point at different disks:

| Path | Must be | Used by |
|---|---|---|
| `nvme-Patriot_P400L_4000GB_P400LDDBA25050890007` | the **4TB Patriot** (gets wiped) | `hosts/rhea/disko.nix` |
| `nvme-eui.002538db31a00ce3` | the **1TB Samsung** (Windows) | `KEEP_DISK` for rhea in `install.sh` (kept, never wiped) |

If a name differs, fix it in `/tmp/nixos` before continuing. **Never run disko until the Patriot path is right.**
NVMe numbering (`nvme0n1`/`nvme1n1`) can swap between boots, so only the by-id names are reliable.

### 3. Partition, format and mount with disko

```bash
nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --flake /tmp/nixos#rhea
```

It asks for confirmation before wiping. Result: ESP on `/mnt/boot`, ext4 root on `/mnt`.

### 4. Repo and sops host key into the new system

```bash
mkdir -p /mnt/home/iztiev /mnt/var/lib/sops-nix
cp -a /tmp/nixos /mnt/home/iztiev/nixos
nix-shell -p git --run "git -C /mnt/home/iztiev/nixos remote set-url origin git@github.com:iztiev/nixos.git"   # push over SSH later

# Carry the WiFi connection over, so the new system is online at first boot
# (NetworkManager keyfiles work the same with the iwd backend used by the config)
mkdir -p /mnt/etc/NetworkManager/system-connections
cp /etc/NetworkManager/system-connections/*.nmconnection /mnt/etc/NetworkManager/system-connections/
chmod 600 /mnt/etc/NetworkManager/system-connections/*

```

The new system decrypts its secrets with its own SSH host key. Create it now and re-encrypt the secrets for it,
using the admin key (kept only in this live session's `/tmp`):

```bash
mkdir -p /mnt/etc/ssh
ssh-keygen -q -t ed25519 -N "" -C root@rhea -f /mnt/etc/ssh/ssh_host_ed25519_key
nix-shell -p ssh-to-age sops
cd /mnt/home/iztiev/nixos
R=$(ssh-to-age < /mnt/etc/ssh/ssh_host_ed25519_key.pub)
sed -i "s|^\(  - &rhea \)age1[a-z0-9]*|\1$R|" .sops.yaml      # rhea's line now names the new key
cat > /tmp/admin.txt; chmod 600 /tmp/admin.txt                    # paste AGE-SECRET-KEY-1…, then Ctrl-D
for f in secrets/*.yaml; do SOPS_AGE_KEY_FILE=/tmp/admin.txt sops updatekeys -y "$f"; done
```

**Check the host key before installing.** If it can't decrypt, there is no login: root is locked and your
password comes from sops.

```bash
ssh-to-age -private-key -i /mnt/etc/ssh/ssh_host_ed25519_key -o /tmp/host-age.txt
HOME=/var/empty SOPS_AGE_KEY_FILE=/tmp/host-age.txt sops -d --extract '["iztiev-password"]' secrets/common.yaml >/dev/null && echo KEY OK
rm /tmp/host-age.txt /tmp/admin.txt
```

It must print `KEY OK`. If it doesn't, check that `.sops.yaml` got the new key and `updatekeys` ran without errors.
After the first boot, commit and push `.sops.yaml` and `secrets/` from `~/nixos`.

### 5. Install

```bash
nixos-install --flake /mnt/home/iztiev/nixos#rhea --no-root-passwd
reboot          # pull the USB stick
```

`--no-root-passwd`: root stays locked. Use `sudo` as `iztiev`, whose password comes from sops.
`~/nixos` is copied in as root; an activation script in the config gives it to `iztiev` (already during the install, then at every boot and switch).
If `flake.lock` was missing an input (e.g. `disko`), Nix adds it during the build. Commit the updated lock afterwards.

### 6. First boot: Secure Boot happens automatically

Lanzaboote (`modules/nixos/hardware/secure-boot.nix`) handles it:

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

- **No login / wrong password:** the secrets weren't encrypted for this machine's SSH host key. Boot an older
  generation or the installer ISO; on a machine with the admin key, put this host's `ssh-to-age` recipient in `.sops.yaml`,
  run `sops updatekeys` on `secrets/*.yaml`, then rebuild.
- **Keys never enrolled** (`sbctl status` shows Setup Mode: Enabled + Secure Boot: Disabled after two boots):
  firmware wasn't in Setup Mode. Redo step 1 (Boot → Secure Boot → Reset To Setup Mode) and reboot; systemd-boot enrolls on that boot.
- **Keys gone after a BIOS update:** Q-Flash restores the factory keys. NixOS won't boot with Secure Boot on (unknown signature).
  Redo step 1 and reboot; the keys in `/var/lib/sbctl` are enrolled again automatically.
- **Black screen / no POST after enrollment:** Microsoft keys missing for the GPU option ROM. Clear CMOS to recover
  (CLR_CMOS jumper/button on the board, see the manual). `includeMicrosoftKeys` must stay `true`.
- **No WiFi after first boot:** the connection wasn't copied in step 4 (e.g. you used `wpa_supplicant`). Run `nmtui` once.
  If you add WiFi from the desktop applet, make it available to all users with the password stored system-wide, so it connects
  before login (e.g. for SSH), not only after your session starts.
- **Booting Windows:** use the firmware boot menu (F12 on this Gigabyte board) → *Windows Boot Manager*. NixOS
  deliberately adds no Windows entry to systemd-boot; Windows boots from its own ESP on the Samsung.

---

## Verifying the system

```bash
nvidia-smi                    # NVIDIA driver loaded
echo $XDG_SESSION_TYPE        # wayland
sudo bootctl status           # Secure Boot: enabled
lsblk -f                      # nvme ESP (vfat) + root (ext4)
fc-list | grep Izosevka       # Izosevka font present
claude --version              # Claude Code available
tailscale status              # in the mesh VPN with thea and xraya (docs/mesh-vpn.md)
```

---

## WoW server

A private 3.3.5a server with bots (`modules/nixos/services/azeroth-server.nix`), for
playing on rhea itself: `set realmlist 127.0.0.1` in the client. It starts and stops with rhea; `azeroth stop`
frees its memory and cores until the next boot. The project's clone is `~/Games/azeroth`; `nixos-rebuild` never compiles or restarts it.

```bash
wow                          # tmux session for the commands below: attach, or create it
azeroth setup                # in there: install, or apply changed settings/characters (compiles)
azeroth start                # stop, status, logs
azeroth console              # account create <login> <password>; leave with Ctrl-P Ctrl-Q
azeroth backup               # also daily at 04:30, the last 14 in ~/Games/azeroth/backups
azeroth restore ~/Games/azeroth/backups/acore-<date>.tar
azeroth addons               # pack the client's current addons into ~/Games/azeroth/client-dist/client-addons.zip
```

- **Limits:** cores 4-7 (half of the CPU), 10 GB for the world and 4 GB for the database
  (`cpuset`, `memory`).
- **First setup:** the secret `azeroth-db-password` must be in `secrets/hosts/rhea.yaml` before the
  rebuild. Don't interrupt the first start: it fills the bots' database.
- **Bonuses** (`azeroth/mod.cpp`) go to the characters in `hosts/rhea/default.nix`, not to
  bots; among them x6 looted money, quest money, gray items and vendor sales,
  x5 reputation, x3 honor,
  x2 badges and other tokens, x3 mana from potions, certain quest item drops, x3 gathered materials,
  x3 recipe drops, x10 recipe discoveries, rare mounts at 15% or more, four 36-slot bags for a new character,
  x50 weapon and defense skill gains with every attack, three skill points at a time in every profession and lockpicking, fifty in herbalism, mining and skinning (from gray veins, herbs and skins too), quests, mobs (gray ones too) and discovered areas below their level giving the experience, and quests and mobs also the money, of their level, all primary professions instead of two, any profession rank learned bringing the whole expansion at once (skill 300, 375 or 450 and every recipe, listed in `azeroth/recipes.h`), the racial abilities of all races, x2
  damage, half as long control effects outside dungeons and raids, and the
  shaman's Riptide as a self-heal. Classes other than warrior also get a protection warrior's
  armor, casts that hits don't delay, and a twentieth of the threat.
- Gear doesn't lose durability, and raids reset every day at 04:00 UTC (09:00 in Almaty), for anyone.
- **Never** `docker compose down -v` in there: it deletes the characters.
- The backups are on rhea's own disk only, and contain the database password.
