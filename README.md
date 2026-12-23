# NixOS fleet

One flake for all my machines: workstations, a home server and Hetzner servers. Built on
nixos-unstable with flakes, disko, sops-nix and Home Manager. Each machine is `hosts/<name>`,
and shared modules stay off until a host or its role turns them on.

**Machines:** rhea (desktop) · thea (ARM laptop) · gaia (home container server) · xraya (web front,
Hetzner) · anthea (mesh VPN server, Hetzner) · freya (Seafile, Hetzner) · hestia (apps, Hetzner), linked by a mesh VPN. See
[Infrastructure](#infrastructure).

---

## Repository layout

```
flake.nix               inputs, and one nixosConfiguration per hosts/<name>
hosts/<name>/           each machine: what it turns on, its disk layout, its own guide (README.md)
modules/nixos/          shared modules (hardware, services, desktop, roles), all off by default
modules/home-manager/   shared Home Manager modules
home-manager/home.nix   the iztiev user
secrets/, .sops.yaml    sops secrets and who can decrypt them
install.sh              install a workstation or gaia from a live system
scripts/                rebuild.sh (rebuild any machine from here), reboot.sh (reboot one,
                        also into a specialisation), cleanup.sh (clean up its Nix store),
                        install.sh (install a Hetzner server), xraya.sh (xraya's proxy
                        clients), anthea.sh (the mesh VPN)
docs/                   guides that aren't about one machine
devshells/              development shells per project: develop <name> (nix develop ~/nixos#<name>)
```

A NixOS module is switched on by an option it declares, e.g. `services.podman-custom.enable`
in `modules/nixos/services/podman.nix`; hosts and roles set these.

Containers are rootless Podman everywhere, and `docker` is Podman; a project that needs the real
Docker gets it from its dev shell ([Dev shells](#dev-shells)).

---

## Guides

| Guide | For |
|---|---|
| [`hosts/rhea/README.md`](hosts/rhea/README.md) | installing rhea: the installer ISO, dual boot with Windows, Secure Boot |
| [`hosts/thea/README.md`](hosts/thea/README.md) | installing thea from its installer ISO; the llm entry |
| [`docs/hetzner-servers.md`](docs/hetzner-servers.md) | adding, installing and updating Hetzner servers |
| [`hosts/gaia/README.md`](hosts/gaia/README.md) | gaia: reaching it, multiclaude, updating, T2 hardware notes |
| [`hosts/xraya/README.md`](hosts/xraya/README.md) | xraya: websites, deploys, reinstalling |
| [`hosts/anthea/README.md`](hosts/anthea/README.md) | anthea: Headscale, deploys, reinstalling |
| [`hosts/freya/README.md`](hosts/freya/README.md) | freya: Seafile, buckets, backups, reinstalling |
| [`hosts/hestia/README.md`](hosts/hestia/README.md) | hestia: Kavita (books from Seafile) |
| [`docs/mesh-vpn.md`](docs/mesh-vpn.md) | the mesh VPN: names, access, adding and reinstalling machines |
| [`docs/backups.md`](docs/backups.md) | restic backups to the Storage Box, adding a host |

---

## Daily workflow

```bash
# Rebuild and activate this machine from ~/nixos as it is
rebuild

# Update all flake inputs, rebuild, then commit and push flake.lock
update

# Rebuild another machine from here (built there, asks for its sudo password);
# with a specialisation's name, into it (./scripts/rebuild.sh thea llm)
./scripts/rebuild.sh <host> [<specialisation>]

# Reboot another machine from here, also into one of its boot entries (e.g. thea's
# llm model server); waits until it's back and shows what it runs
./scripts/reboot.sh <host> [main | <specialisation>]

# Clean up a machine's Nix store from here, as `cleanup` does on rhea and thea: keeps the
# newest two system generations, collects garbage, optimises (asks for its sudo password)
./scripts/cleanup.sh <host>

# A project's development shell (see Dev shells below); `develop` alone lists them
develop <name>

# Claude Code agents in tmux, kept running when you disconnect (e.g. on gaia)
multiclaude

# Test a config change without making it permanent across reboots
sudo nixos-rebuild test --flake ~/nixos

# Roll back to the previous generation
sudo nixos-rebuild switch --flake ~/nixos --rollback

# List all generations
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

---

## Dev shells

Per-project toolchains in `devshells/<name>.nix`, entered with `develop <name>` (= `nix develop
~/nixos#<name>`) from the project's folder; `develop` alone lists them. Start `claude` inside the
shell, so its commands get the same tools. Available on x86 and ARM (rhea, thea, gaia).

| Shell | For | What's in it |
|---|---|---|
| `dip-liquid-mx` | dip-liquid-mx (Python, SAML) | Python 3.14, uv, compilers' headers for pip builds (libxml2, libxslt, xmlsec, openssl, …), libraries manylinux wheels expect |
| `liquid-gen-apps` | liquid-gen-apps (webDB, OpenProject, Nextcloud) | Python 3.14 with jinja2, uv/uvx, curl, openssl, and the real Docker with Compose instead of Podman |

**Docker in `liquid-gen-apps`:** the project's configs rely on Docker's embedded DNS, which Podman
doesn't have. Entering the shell starts the user's rootless Docker daemon as a transient user
service; nothing of Docker is installed system-wide. Inside the shell `docker` is Docker and
`DOCKER_HOST` its socket; outside, `docker` stays Podman. There is one daemon per user, shared by
every shell and agent using Docker; it keeps running after the shell exits, until
`systemctl --user stop docker-rootless`, logout, or on gaia (lingering) a reboot. Stopping it ends
every running container, also other sessions' (an acceptance run once): check `docker ps` first.
Its images and containers are in `~/.local/share/docker`, apart from Podman's.

New shell: add `devshells/<name>.nix` and a line for it in `devShells` in `flake.nix`.

---

## Infrastructure

### Machines

| Host | Hardware | Where | Role | Status |
|---|---|---|---|---|
| **rhea** | AMD + NVIDIA RTX 4080 Super desktop | home | main workstation: COSMIC, Podman with GPU, Steam, Secure Boot | installed |
| **thea** | ASUS Zenbook A16, Snapdragon X2 (aarch64) | home / roaming | laptop workstation: COSMIC, Podman | installed |
| **gaia** | MacBook Pro 16" 2019 (T2) | home (other router) | headless home server: Podman, Claude Code agents (`multiclaude`) | installed |
| **xraya** | Hetzner Cloud x86 | Helsinki (hel1) | public web front (Caddy behind xray) | installed |
| **anthea** | Hetzner Cloud x86 | own public IP | Headscale at `tailscale.iztiev.dev` (mesh VPN control server, relay, STUN), backed up nightly | installed |
| **freya** | Hetzner Cloud x86 | Helsinki, private network | Seafile Pro at `drive.iztiev.dev`, files in HEL1 Object Storage, backed up nightly | installed |
| **hestia** | Hetzner Cloud x86 | Helsinki, private network | apps: Kavita at `books.iztiev.dev` (books from Seafile's "Books"), backed up nightly | installed |

Roles (`modules/nixos/roles/`): every host gets `common` (users, SSH, sops, locale, git identity and
the GitHub key, so any machine can commit and push this repo). Workstations add `desktop` (GUI,
Home Manager apps, Kitty as the terminal); gaia adds `homeServer` (headless, always on, Home
Manager's shell side); the Hetzner servers add `minimal` (no Home Manager, dev tools or docs).
rhea, thea and gaia add `developer` (the work Nexus for pip and npm, its Docker registry, nix-ld, nvtop).
They also share folders through Seafile libraries on freya (`services.seafile-sync.folders`;
`seaf-cli status` shows them): `~/Documents` on all three, `~/Music` on rhea and thea.
Each host's own parts are in `hosts/<name>/default.nix`.

Secrets (`secrets/`, recipients in `.sops.yaml`): `common.yaml` every host (passwords, git email,
GitHub key) · `workstation.yaml` rhea, thea (emails, SSH keys, VLESS, Wi-Fi) · `developer.yaml`
rhea, thea, gaia (Nexus) · `seafile-sync.yaml` rhea, thea, gaia (Seafile account for the folder
sync) · `hosts/<host>.yaml` one machine · `hostkeys/<host>.yaml` admin only
(host keys kept for reinstalls). Edit with the admin age key: `sops secrets/<file>.yaml`.

### Network

```mermaid
flowchart TB
    internet(("internet"))

    subgraph home["Home"]
        rhea["rhea<br/>desktop"]
        thea["thea<br/>laptop"]
        gaia["gaia<br/>home server<br/>(Podman, Claude agents)"]
    end

    subgraph hetzner["Hetzner, Helsinki"]
        subgraph xraya["xraya: the public web front"]
            caddy["Caddy<br/>HTTP/HTTPS, IPv4 + IPv6"]
            redirects["iztiev.dev<br/>redirects to GitHub"]
        end
        anthea["anthea<br/>Headscale, own public IP"]
        subgraph private["private network"]
            freya["freya<br/>Seafile Pro (Podman)"]
            hestia["hestia<br/>apps: Kavita"]
        end
        bucket[("HEL1 Object Storage<br/>3 buckets: Seafile's files")]
    end

    storagebox[("Storage Box, Falkenstein<br/>restic backups")]

    internet -- "HTTPS" --> caddy
    home -- "deploys over SSH" --> hetzner
    caddy -- "iztiev.dev" --> redirects
    home <-- "mesh VPN (ts.iztiev.dev)" --> xraya & hestia
    home -- "mesh: login, relay (HTTPS 443, STUN 3478)" --> anthea
    caddy -- "drive.iztiev.dev, private IP" --> freya
    caddy -- "books.iztiev.dev, private IP" --> hestia
    hestia -. "syncs the Books library (via Caddy)" .-> freya
    freya --> bucket
    anthea -- "restic" --> storagebox
    freya -- "restic" --> storagebox
    hestia -- "restic" --> storagebox
```

The machines log into each other by name (`ssh gaia`, `ssh xraya`), each
with its own key (`keys/users/`), and host keys are pinned (`keys/hosts/`). From anywhere, the mesh
VPN reaches them as `<host>.ts.iztiev.dev`: rhea, thea, gaia, xraya and hestia are in it
([`docs/mesh-vpn.md`](docs/mesh-vpn.md)).

### Deploying

| What | How |
|---|---|
| A workstation or gaia, on itself | `rebuild` (`nixos-rebuild switch --flake ~/nixos --sudo`) |
| A workstation or gaia, fresh install | the [installer ISO](#installer-isos), then `fleet-install`; see the host's guide (`hosts/<name>/README.md`) |
| A Hetzner server, install | `./scripts/install.sh <host>` (see [`docs/hetzner-servers.md`](docs/hetzner-servers.md)) |
| Any machine, from another one | `./scripts/rebuild.sh <host>` (built there; then pulls its `~/nixos`, if it has one) |
| xraya's proxy clients | `./scripts/xraya.sh add/remove` (see [`hosts/xraya/README.md`](hosts/xraya/README.md)) |
| A machine into the mesh VPN | `./scripts/anthea.sh key <host>`, then rebuild it (see [`docs/mesh-vpn.md`](docs/mesh-vpn.md)) |

The Hetzner servers hold no copy of this repo: a workstation evaluates the config and the server
builds and activates it. Every build records its commit: `nixos-version --configuration-revision`.

### Installer ISOs

rhea, thea and gaia are installed from the fleet's own installer ISOs: NixOS's graphical installer
(COSMIC desktop) with Bitwarden for the sops admin key, and *Install fleet machine* / `fleet-install`,
which runs this repo's `install.sh`. They are built in the private repo
[iztiev/nixos-iso](https://github.com/iztiev/nixos-iso) (`~/Projects/github/iztiev/nixos-iso`,
its README tells how) and kept in Seafile's **"Installers"** library on freya:

| File | Machines | Built on |
|---|---|---|
| `nixos-fleet-amd64-26.11.iso` (+ `.sha256`) | rhea, gaia (t2linux kernel: the T2 Mac and PCs) | rhea |
| `nixos-fleet-aarch64-26.11.iso` (+ `.sha256`) | thea (its kernel, device tree and ASUS firmware) | thea |

```bash
sha256sum -c nixos-fleet-amd64-26.11.iso.sha256    # next to the downloaded ISO
sudo dd if=nixos-fleet-amd64-26.11.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

Keep them private: the aarch64 ISO contains ASUS firmware that may not be redistributed. When this
repo bumps a kernel input (`glymur-flake`/`nixpkgs-glymur` for thea, `nixos-hardware` for gaia), bump
it in nixos-iso too and rebuild the ISO (`./build-iso.sh <arch> 26.11-1` and upload it).

### Planned

- **freya:** install it (`./scripts/install.sh freya`, [`hosts/freya/README.md`](hosts/freya/README.md)).
- **Backups:** a second copy off Hetzner; maybe a copy of Seafile's buckets on the Storage Box
  ([`docs/backups.md`](docs/backups.md)).
