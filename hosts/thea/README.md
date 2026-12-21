# thea: install guide

ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme (aarch64), 1 TB Samsung SSD. NixOS only:
Windows is gone. Its config is `hosts/thea/default.nix`; the rest of the fleet is described in the
[main README](../../README.md).

The NixOS ISO can't boot thea: the firmware gives Linux no usable hardware description (ACPI), so
the boot loader has to bring a device tree, and the stock NixOS kernel can't drive the screen. The
**Omarchy Snapdragon live USB** can, so thea is installed from there, following the NixOS manual's
"installing from another distribution" path. The installed system gets its patched kernel, device
tree and ASUS firmware from [glymur-flake](https://github.com/burk3/glymur-flake)
(`hardware.asus-zenbook-a16.*`).

| Disk | Model | Role |
|---|---|---|
| NixOS | Samsung MZVL81T0HFLB 1 TB | **wiped** entirely (`hosts/thea/disko.nix`: 2G ESP + ext4, no encryption) |

---

## 0. Before you start

- **Back up anything on thea.** The whole disk gets wiped.
- Have the sops **admin age key** (`AGE-SECRET-KEY-1…`) at hand (password manager). The install needs
  it to re-encrypt the secrets for thea's new host key. Without it there is no login:
  `users.mutableUsers = false` and the password comes from sops.
- Write the **Omarchy Snapdragon ISO** (`omarchy-<version>-snapdragon.iso`) to a USB stick.
- **Secure Boot off** in the firmware setup. NixOS on thea doesn't use it (Lanzaboote can't load a
  device tree yet), so its unsigned boot loader only starts with Secure Boot disabled.
- Plug thea into power: the kernel is compiled during the install, which takes a while.

## 1. Boot the Omarchy live session

Boot the USB stick from the firmware's boot menu (on ASUS laptops usually **Esc** at power-on, or
from the firmware setup) and start the live session. Connect to Wi-Fi there (Omarchy uses iwd: its
Wi-Fi menu, or `iwctl`).

## 2. Run install.sh

Open a terminal:

```bash
sudo -i
bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)
```

If `iztiev.dev` is unreachable: `https://raw.githubusercontent.com/iztiev/nixos/main/install.sh`.

What it asks and does:

1. **Install Nix?** Omarchy has none: answer yes. The script installs it with the official
   installer and continues in the same shell. `nixos-install` and `nixos-generate-config` come from
   nixpkgs automatically.
2. **Which machine?** `thea`. It refuses a machine of another CPU type (e.g. `rhea` on this ARM
   laptop).
3. **The disk:** it checks the Samsung's `/dev/disk/by-id/…` path from `hosts/thea/disko.nix`
   against the hardware and shows it.
4. **The admin age key:** type it (shown as you type). It **verifies the key decrypts the secrets
   before anything is wiped**.
5. **`WIPE`:** disko partitions and formats the disk.
6. It copies the repo into the new system and generates `hardware-configuration.nix` if thea's is
   still a placeholder. It puts back thea's SSH host key from `secrets/hostkeys/thea.yaml`, so the
   secrets and the other machines' trust stay as they are. Without a stored key it makes and stores
   a new one, makes it a recipient in `.sops.yaml`, re-encrypts `secrets/` and writes
   `keys/hosts/thea.pub`. Either way it checks the host key alone can decrypt the secrets. The admin
   key isn't copied over.
7. `nixos-install`. Most packages download, but the patched kernel is **compiled on thea** (no binary
   cache has it): expect a long wait here.

Reboot and pull the USB stick. systemd-boot starts NixOS with the device tree.

## 3. First boot

1. Log in as iztiev (password from sops).
2. **Wi-Fi:** Omarchy's iwd connections aren't carried over (only NetworkManager ones are): connect
   with `nmtui` or the COSMIC panel. Store the password for all users, so thea is online before
   login too (e.g. for SSH).
3. **If the install made a new host key** (it says so at the end, and lists the changed files):
   from `~/nixos`, `git add -A && git commit -m "thea: install" && git push`, then `rebuild` rhea
   so it trusts thea's new host key. With the stored key reused there's nothing to commit.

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
./scripts/rebuild.sh thea switch --specialisation llm   # the same from another machine
```

`reboot` boots the entry once; the boot menu default stays the desktop. The GPU's usage shows as
0% in nvtop even while it works; its memory use is the reliable sign.
