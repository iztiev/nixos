# NixOS fleet

One flake for all my machines: workstations, a home server and Hetzner servers. Built on
nixos-unstable with flakes, disko, sops-nix and Home Manager. Each machine is `hosts/<name>`,
and shared modules stay off until a host or its role turns them on.

**Machines:** rhea (desktop) · thea (ARM laptop) · gaia (home container server) · xraya (web front,
Hetzner) · anthea (mesh VPN server, Hetzner), linked by a mesh VPN. See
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
install.sh              install a workstation from a live system
scripts/                rebuild.sh (rebuild any machine from here), install.sh (install a
                        Hetzner server), xraya.sh (xraya's proxy clients), anthea.sh (the mesh VPN)
docs/                   guides that aren't about one machine
devshells/              development shells per project: develop <name> (nix develop ~/nixos#<name>)
```

A NixOS module is switched on by an option it declares, e.g. `services.podman-custom.enable`
in `modules/nixos/services/podman.nix`; hosts and roles set these.

---

## Guides

| Guide | For |
|---|---|
| [`hosts/rhea/README.md`](hosts/rhea/README.md) | installing rhea: NixOS ISO, dual boot with Windows, Secure Boot |
| [`hosts/thea/README.md`](hosts/thea/README.md) | installing thea from the Omarchy live USB |
| [`docs/hetzner-servers.md`](docs/hetzner-servers.md) | adding, installing and updating Hetzner servers |
| [`hosts/xraya/README.md`](hosts/xraya/README.md) | xraya: websites, deploys, reinstalling |
| [`hosts/anthea/README.md`](hosts/anthea/README.md) | anthea: Headscale, deploys, reinstalling |
| [`docs/mesh-vpn.md`](docs/mesh-vpn.md) | the mesh VPN: names, access, adding and reinstalling machines |
| [`docs/backups.md`](docs/backups.md) | restic backups to the Storage Box, adding a host |

---

## Daily workflow

```bash
# Rebuild and activate
rebuild
# (alias for: nixos-rebuild switch --flake ~/nixos --sudo, which picks the config named after the
#  hostname, and evaluates as you, so private inputs are fetched with your SSH key)

# Update all flake inputs
update
# (alias for: nix flake update --flake ~/nixos)
# Then rebuild to apply

# Test a config change without making it permanent across reboots
sudo nixos-rebuild test --flake ~/nixos

# Roll back to the previous generation
sudo nixos-rebuild switch --flake ~/nixos --rollback

# List all generations
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

---

## Infrastructure

### Machines

| Host | Hardware | Where | Role | Status |
|---|---|---|---|---|
| **rhea** | AMD + NVIDIA RTX 4080 Super desktop | home | main workstation: COSMIC, Podman with GPU, Steam, Secure Boot | installed |
| **thea** | ASUS Zenbook A16, Snapdragon X2 (aarch64) | home / roaming | laptop workstation: COSMIC, Podman | installed |
| **gaia** | MacBook Pro 16" 2019 (T2) | home (other router) | headless container server (Podman) | prepared, not installed (still Ubuntu) |
| **xraya** | Hetzner Cloud x86 | Helsinki (hel1) | public web front (Caddy), Seafile for now | installed |
| **anthea** | Hetzner Cloud x86 | own public IP | Headscale at `tailscale.iztiev.dev` (mesh VPN control server, relay, STUN), backed up nightly | installed |
| **freya** | Hetzner Cloud | Helsinki, private network | Seafile, files in a HEL1 Object Storage bucket | planned |

Roles (`modules/nixos/roles/`): every host gets `common` (users, SSH, sops, locale). Workstations add
`desktop` (GUI, Home Manager apps); single-purpose servers add `minimal` (no Home Manager,
dev tools or docs). rhea, thea and gaia add `developer` (the work Nexus for pip and npm, and its
Docker registry). Each host's own parts are in `hosts/<name>/default.nix`.

### Network

```mermaid
flowchart TB
    internet(("internet"))

    subgraph home["Home"]
        rhea["rhea<br/>desktop"]
        thea["thea<br/>laptop"]
        gaia["gaia<br/>container server<br/>(LAN only)"]
    end

    subgraph hetzner["Hetzner, Helsinki"]
        subgraph xraya["xraya: the public web front"]
            caddy["Caddy<br/>HTTP/HTTPS, IPv4 + IPv6"]
            seafile_now["Seafile (for now)<br/>Podman"]
            redirects["iztiev.dev<br/>redirects to GitHub"]
        end
        anthea["anthea<br/>Headscale, own public IP"]
        subgraph private["private network"]
            freya["freya (planned)<br/>Seafile"]
        end
        bucket[("HEL1 Object Storage<br/>bucket (planned)")]
    end

    storagebox[("Storage Box, Falkenstein<br/>restic backups")]

    internet -- "HTTPS" --> caddy
    home -- "deploys over SSH" --> hetzner
    caddy -- "Seafile domain" --> seafile_now
    caddy -- "iztiev.dev" --> redirects
    home <-- "mesh VPN (ts.iztiev.dev)" --> xraya
    home -- "mesh: login, relay (HTTPS 443, STUN 3478)" --> anthea
    caddy -. "private IP" .-> freya
    freya -.-> bucket
    anthea -- "restic" --> storagebox
    freya -. "restic" .-> storagebox
```

Dashed lines are planned. The machines log into each other by name (`ssh gaia`, `ssh xraya`), each
with its own key (`keys/users/`), and host keys are pinned (`keys/hosts/`). From anywhere, the mesh
VPN reaches them as `<host>.ts.iztiev.dev`: rhea, thea and xraya are in it, gaia joins at install
([`docs/mesh-vpn.md`](docs/mesh-vpn.md)).

### Deploying

| What | How |
|---|---|
| A workstation, on itself | `rebuild` (alias for `nixos-rebuild switch --flake ~/nixos --sudo`) |
| A workstation, fresh install | `install.sh` from a live USB, see the host's guide (`hosts/<name>/README.md`) |
| A Hetzner server, install | `./scripts/install.sh <host>` (see [`docs/hetzner-servers.md`](docs/hetzner-servers.md)) |
| A Hetzner server, update | `./scripts/rebuild.sh <host>` |
| Any machine, from another one | `./scripts/rebuild.sh <host>` (built there; also pulls its `~/nixos`) |
| xraya's proxy clients | `./scripts/xraya.sh add/remove` (see [`hosts/xraya/README.md`](hosts/xraya/README.md)) |
| A machine into the mesh VPN | `./scripts/anthea.sh key <host>`, then rebuild it (see [`docs/mesh-vpn.md`](docs/mesh-vpn.md)) |

The Hetzner servers hold no copy of this repo: a workstation evaluates the config and the server builds and
activates it. Every build records its commit: `nixos-version --configuration-revision`.

### Planned

- **gaia:** install NixOS (it joins the mesh by itself, its keys are ready).
- **freya:** Seafile off xraya, files in a HEL1 bucket once Hetzner takes new buckets there again.
- **Backups:** freya to the same Storage Box (anthea already backs up there, see
  [`docs/backups.md`](docs/backups.md)); later a second copy off Hetzner.
