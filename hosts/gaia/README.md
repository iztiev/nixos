# gaia: home server

MacBook Pro 16" 2019 (MacBookPro16,1: i9-9980HK, 32 GB, Apple T2), NixOS only (macOS removed),
lid closed, on the charger, wired Ethernet through a USB-C adapter. Headless: no GUI, used over
SSH. Runs rootless Podman containers and Claude Code agents (`multiclaude`). Its config is
`hosts/gaia/default.nix` (role `homeServer`, plus `developer`); the rest of the fleet is described
in the [main README](../../README.md).

## Reaching it

| From | How |
|---|---|
| rhea, thea at home | `ssh gaia` (192.168.100.100, behind the other router) |
| anywhere | `ssh gaia.ts.iztiev.dev` (mesh VPN, [`docs/mesh-vpn.md`](../../docs/mesh-vpn.md)) |

Logins use each machine's own key (`keys/users/`); gaia's host key is pinned (`keys/hosts/gaia.pub`).

## Working on it

```bash
ssh gaia
multiclaude                  # tmux with four Claude Code panes; survives disconnects
develop liquid-gen-apps      # a project's dev shell (devshells/), then start claude in it
```

- **multiclaude:** detach with Ctrl+B d, or just drop the connection; `multiclaude` brings the same
  session back with the agents still running. `multiclaude <name>` for another session,
  `multiclaude ls` to list them. Not kept across reboots.
- **git:** commits as Timur Izmagambetov, pushes to GitHub with the GitHub key, like every machine
  (`roles/common.nix`, secrets in `secrets/common.yaml`).
- **Work Nexus** (`roles/developer.nix`): pip and npm use it (`~/.netrc`, `~/.config/pip/pip.conf`,
  `~/.npmrc`), and Podman is logged into `docker.env.liquidvu.com`.
- **Images from the clipboard** can't be pasted into Claude Code here: it reads gaia's clipboard,
  not the one of the machine you type on. Copy the file over (`scp shot.png gaia:`) and give the path.

## Updating

From rhea or thea, without logging in (asks for iztiev's sudo password on gaia, then pulls gaia's
`~/nixos` to the deployed commit):

```bash
./scripts/rebuild.sh gaia
```

Or on gaia itself: `cd ~/nixos && git pull && rebuild`.

## Containers

Rootless Podman as iztiev; `docker` and `docker compose` are Podman
(`modules/nixos/services/podman.nix`). Linger starts iztiev's user services at boot, so containers
with `restart: always` / `unless-stopped` come back after a reboot. Published ports go through the
NixOS firewall: open them in `networking.firewall.allowedTCPPorts` in `hosts/gaia/default.nix`.

## WoW server

A private 3.3.5a server with bots (`modules/nixos/services/azeroth-server.nix`), on the home
network: `set realmlist 192.168.100.100` in the client. It starts and stops with gaia. The project's
clone is `~/azeroth`; `nixos-rebuild` never compiles or restarts it.

```bash
wow                          # tmux session for the commands below: attach, or create it
azeroth setup                # in there: install, or apply changed settings/characters (compiles)
azeroth start                # stop, status, logs
azeroth console              # account create <login> <password>; leave with Ctrl-P Ctrl-Q
azeroth backup               # also daily at 04:30, the last 14 in ~/azeroth/backups
azeroth restore ~/azeroth/backups/acore-<date>.tar
azeroth addons               # ~/azeroth/client-dist/client-addons.zip for the client
```

- **First setup:** the secret `azeroth-db-password` must be in `secrets/hosts/gaia.yaml` before the
  rebuild. Don't interrupt the first start: it fills the bots' database.
- **Bonuses** (`azeroth/mod.cpp`) go to the characters in `hosts/gaia/default.nix`, not to
  bots; among them x5 looted and quest money outside dungeons and raids, x5 reputation, x3 honor,
  x2 badges and other tokens, x3 mana from potions, certain quest item drops, x3 gathered materials,
  x3 recipe drops, rare mounts at 15% or more, four 36-slot bags for a new character,
  x2 weapon and defense skill gains, a fishing point for every fish caught, all primary professions instead of two, x1.5
  damage, half as long control effects outside dungeons and raids, and the
  shaman's Riptide as a self-heal. Classes other than warrior also get a protection warrior's
  armor, casts that hits don't delay, and a tenth of the threat.
- Gear doesn't lose durability, and raids reset every day at 04:00 UTC (09:00 in Almaty), for anyone.
- **Never** `docker compose down -v` in there: it deletes the characters.
- The backups are on gaia's own disk only, and contain the database password.

## Hardware notes (T2)

- **Kernel:** the t2linux kernel (nixos-hardware `apple-t2`), built from nixpkgs-stable, so it
  comes prebuilt from the t2linux cache (`cache.soopy.moe`) instead of compiling for an hour.
- **Screen:** the Intel iGPU drives the panel. `fbcon=map:1` keeps the text console on it: without
  it the console fell back to a dummy device when amdgpu took the firmware framebuffer, and the
  screen stayed black. It blanks after a minute (`consoleblank=60`); a key brings it back.
- **Network:** static 192.168.100.100/24 on any `en*` interface, except the T2 chip's internal link
  (`cdc_ncm`, MAC `ac:de:48:00:11:22`), which is left unmanaged. With the address on that link too,
  part of the traffic went into the T2 chip and was lost (`ssh gaia` failed, the mesh fell back to
  relays).
- **Battery** held at 80% (udev rule), **lid** ignored, no sleep (`roles/home-server.nix`).
- No Wi-Fi or Bluetooth firmware: not needed on Ethernet.

## Reinstalling

From the fleet's **amd64 installer ISO** (`nixos-fleet-amd64-26.11.iso` in Seafile's "Installers"
library, see [Installer ISOs](../../README.md#installer-isos)): its t2linux kernel runs on the T2 Mac,
which a stock NixOS ISO doesn't drive well. A T2 Mac boots a USB stick only with Startup Security
Utility (macOS Recovery) set to *No Security* and *Allow booting from external media*; hold
**Option** (⌥) at power-on and pick *EFI Boot*. Plug in Ethernet (the ISO has no T2 Wi-Fi firmware),
then *Install fleet machine* or `fleet-install`, as in the [rhea guide](../rhea/README.md) (no Secure
Boot, no second disk). The installer reuses gaia's host key from `secrets/hostkeys/gaia.yaml`, so
nothing in the repo changes and the other machines keep trusting it.
