# thea: install guide

ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme (aarch64), 1 TB Samsung SSD. NixOS only:
Windows is gone. Its config is `hosts/thea/default.nix`; the rest of the fleet is described in the
[main README](../../README.md).

The stock NixOS ISO can't boot thea: the firmware gives Linux no usable hardware description (ACPI),
so the boot loader has to bring a device tree, and the stock kernel can't drive the screen. thea is
installed from the fleet's own **aarch64 installer ISO** instead, which has glymur-flake's kernel,
device tree and ASUS firmware ([Installer ISOs](../../README.md#installer-isos)). The installed system
gets the same from [glymur-flake](https://github.com/burk3/glymur-flake) (`hardware.asus-zenbook-a16.*`).
Without that ISO, the **Omarchy Snapdragon live USB** works too ([below](#without-the-fleet-iso-omarchy)).

| Disk | Model | Role |
|---|---|---|
| NixOS | Samsung MZVL81T0HFLB 1 TB | **wiped** entirely (`hosts/thea/disko.nix`: 2G ESP + ext4, no encryption) |

---

## 0. Before you start

- **Back up anything on thea.** The whole disk gets wiped.
- Have the sops **admin age key** (`AGE-SECRET-KEY-1…`) at hand (Bitwarden, which the installer ISO
  has). The install needs it to re-encrypt the secrets for thea's new host key. Without it there is
  no login: `users.mutableUsers = false` and the password comes from sops.
- Write the fleet's **aarch64 installer ISO** to a USB stick: `nixos-fleet-aarch64-26.11.iso` and its
  `.sha256` from Seafile's "Installers" library (`sha256sum -c`, then `dd`; see
  [Installer ISOs](../../README.md#installer-isos)).
- **Secure Boot off** in the firmware setup. NixOS on thea doesn't use it (Lanzaboote can't load a
  device tree yet), so its unsigned boot loader only starts with Secure Boot disabled.
- Plug thea into power: the kernel is compiled during the install, which takes a while.

## 1. Boot the installer

Boot the USB stick from the firmware's boot menu (**F8** or **Esc** at the ASUS logo, or from the
firmware setup). Its GRUB loads thea's device tree, then a COSMIC desktop starts, logged in. Connect
to Wi-Fi (the panel, or `nmtui` in a terminal).

## 2. Run install.sh

Click **Install fleet machine** (panel or desktop), or run `fleet-install` in a terminal: it runs
`bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)` as root. If `iztiev.dev` is unreachable,
run `sudo bash <(curl -fsSL https://raw.githubusercontent.com/iztiev/nixos/main/install.sh)`. Paste
from Bitwarden with **Ctrl+Shift+V**.

What it asks and does:

1. **Which machine?** `thea`. It refuses a machine of another CPU type (e.g. `rhea` on this ARM
   laptop).
2. **The disk:** it checks the Samsung's `/dev/disk/by-id/…` path from `hosts/thea/disko.nix`
   against the hardware and shows it.
3. **The admin age key:** type it (shown as you type). It **verifies the key decrypts the secrets
   before anything is wiped**.
4. **`WIPE`:** disko partitions and formats the disk.
5. It copies the repo (and the ISO's Wi-Fi connection) into the new system and generates `hardware-configuration.nix` if thea's is
   still a placeholder. It puts back thea's SSH host key from `secrets/hostkeys/thea.yaml`, so the
   secrets and the other machines' trust stay as they are. Without a stored key it makes and stores
   a new one, makes it a recipient in `.sops.yaml`, re-encrypts `secrets/` and writes
   `keys/hosts/thea.pub`. Either way it checks the host key alone can decrypt the secrets. The admin
   key isn't copied over.
6. `nixos-install`. Most packages download. The patched kernel is in no binary cache: if the ISO
   has the same one it is copied from there, otherwise it is **compiled on thea** (a long wait).

Reboot and pull the USB stick. systemd-boot starts NixOS with the device tree.

## 3. First boot

1. Log in as iztiev (password from sops).
2. **Wi-Fi:** the connection from the installer is carried over, so thea is online at once (also
   before login, e.g. for SSH). After an Omarchy install it isn't (iwd's connections aren't copied):
   connect with `nmtui` or the COSMIC panel, with the password stored for all users.
3. **If the install made a new host key** (it says so at the end, and lists the changed files):
   from `~/nixos`, `git add -A && git commit -m "thea: install" && git push`, then `rebuild` rhea
   so it trusts thea's new host key. With the stored key reused there's nothing to commit.

## Without the fleet ISO: Omarchy

If there is no current aarch64 installer ISO (it can only be built on thea), the **Omarchy
Snapdragon live USB** boots thea too, and install.sh runs there through the NixOS manual's
"installing from another distribution" path:

1. Write `omarchy-<version>-snapdragon.iso` to a USB stick, boot it, start the live session and
   connect to Wi-Fi (Omarchy uses iwd: its Wi-Fi menu, or `iwctl`).
2. In a terminal: `sudo -i`, then `bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)`.
3. **Install Nix?** Omarchy has none: answer yes. The script installs it with the official installer
   and continues in the same shell (`nixos-install` and `nixos-generate-config` come from nixpkgs).
   The rest is as in [step 2](#2-run-installsh); the kernel is compiled on thea.
4. First boot: connect to Wi-Fi yourself (step 3 above).

## Checking it

```bash
cat /proc/device-tree/model          # the A16 (device tree loaded)
nmcli device                         # Wi-Fi present
upower -e | grep -i bat              # battery visible
echo $XDG_SESSION_TYPE               # wayland
curl -x socks5h://127.0.0.1:10808 https://ifconfig.me   # the xray proxy works (xraya's address)
tailscale status                     # in the mesh VPN with rhea and xraya (docs/mesh-vpn.md)
```

## Updating later

`rebuild` on thea, as on any workstation. The kernel recompiles only when the glymur-flake pin in
`flake.nix` changes (see the comment there), not with every `update`.

## Troubleshooting

- **Black screen after the boot menu:** the device tree wasn't loaded, or the kernel isn't the
  glymur one. Pick an older generation in the systemd-boot menu.
- **Boot stops in the initrd:** thea opens a root shell there (`boot.initrd.systemd.emergencyAccess`),
  to look at what failed (`journalctl -b`). A driver missing from the initrd belongs in
  `hardware-configuration.nix`.
- **No login / wrong password:** the secrets aren't encrypted for thea's host key. From rhea, with the
  admin key: put thea's `ssh-to-age` recipient in `.sops.yaml`, `sops updatekeys` the files, commit,
  then rebuild thea from an older generation, or reinstall.
- **The NixOS boot loader doesn't start at all:** Secure Boot is still on in the firmware.

## The llm entry (model server)

thea has a second boot entry, "llm": no desktop, and llama-server on the GPU serving Inkling 2 Mini
to the tailnet (setup and measurements: [`llm.nix`](llm.nix), models:
[`llm-models.nix`](llm-models.nix)). pi on rhea and gaia uses it (`/model` → "Inkling 2 Mini
(thea)"); in a browser: http://thea:8080 (not the `.dev` name: browsers force HTTPS on it).

```bash
reboot llm                         # on thea: into the llm entry, once
reboot main                        # back to the desktop
./scripts/reboot.sh thea llm       # the same from another machine; waits until thea is back
rebuild llm                        # rebuild while in it (plain `rebuild` switches to the desktop)
./scripts/rebuild.sh thea llm      # the same from another machine
```

`reboot` boots the entry once; the boot menu default stays the desktop. The GPU's usage shows as
0% in nvtop even while it works; its memory use is the reliable sign.
