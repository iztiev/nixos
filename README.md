# NixOS fleet

One flake for all my machines: workstations, a home server and Hetzner servers. Built on
nixos-unstable with flakes, disko, sops-nix and Home Manager. Each machine is `hosts/<name>`,
and shared modules stay off until a host or its role turns them on.

**Machines:** rhea (desktop) · thea (ARM laptop) · gaia (home Docker server) · xraya (proxy and
web front, Hetzner). See [Infrastructure](#infrastructure).

---

## Repository layout

```
flake.nix                       # All inputs + nixosConfigurations (one per hosts/<name>)
hosts/
  rhea/
    default.nix                 # rhea's system config: turns on the modules it uses
    hardware-configuration.nix  # Kernel modules / CPU only (filesystems come from disko)
    disko.nix                   # Disk layout of the Patriot NVMe (ESP + ext4 root)
    home/                       # rhea-only Home Manager parts (monitor layouts)
    README.md                   # rhea's install guide
  thea/                         # ASUS Zenbook A16, Snapdragon X2 (aarch64); README.md: install guide
  gaia/                         # MacBook Pro 2019 (T2), headless Docker server
  xraya/                        # Hetzner Cloud: xray proxy + web front; README.md: how to work with it
modules/
  nixos/                        # Shared; each feature is off until a host (or role) enables it
    default.nix                 # Imports the four groups below
    hardware/
      nvidia.nix                # NVIDIA, open module, Wayland vars (hardware.nvidia-custom.enable)
      secure-boot.nix           # Lanzaboote replaces systemd-boot (boot.secure-boot.enable)
      printer-scanner.nix       # CUPS, Epson drivers, scanning (services.printer-scanner.enable)
      never-sleep.nix           # No suspend/hibernate at all (services.never-sleep.enable)
    services/
      sops.nix                  # Host-key decryption, passwords; personal secrets (secrets.personal.enable)
      docker.nix                # Rootless Docker, optional NVIDIA GPU (services.docker-custom.enable)
      xray.nix                  # VLESS/REALITY proxy (services.xray-custom.enable)
      xray-server.nix           # VLESS/REALITY server on 443 (services.xray-server.enable)
      seafile-server.nix        # Seafile in Podman behind Caddy (services.seafile-server.enable)
    desktop/
      cosmic.nix                # COSMIC + COSMIC Greeter (services.cosmic.enable)
      kde.nix                   # KDE Plasma 6 + Plasma Login Manager (services.kde.enable)
      steam.nix                 # Steam, optional Proton-GE (services.steam.enable)
      woeusb.nix                # Windows USB installer tool (programs.woeusb.enable)
    roles/
      common.nix                # Every host: users, SSH, locale, nix settings
      desktop.nix               # Workstations (roles.desktop.enable): desktop basics, xray, NCALayer
      minimal.nix               # Single-purpose servers (roles.minimal.enable): no Home Manager, docs, dev tools
  home-manager/                 # Shared Home Manager modules (desktop ones follow the options above)
home-manager/
  home.nix                      # iztiev user: packages, Firefox, git, bash
secrets/                        # sops files: common, workstation, hosts/<name>, hostkeys/<name>
.sops.yaml                      # Who can decrypt what: admin key + each host's key
xraya.sh                        # xraya's proxy clients and deploys (hosts/xraya/README.md)
deploy-hetzner.sh               # (Re)install a Hetzner server from scratch with nixos-anywhere
overlays/default.nix            # Custom nixpkgs overlays (empty stub)
pkgs/default.nix                # Custom derivations (empty stub)
install.sh                      # Install a workstation from a live system (rhea, thea guides)
docs/hetzner-servers.md         # Guide: adding, installing and updating Hetzner servers
```

---

## Guides

| Guide | For |
|---|---|
| [`hosts/rhea/README.md`](hosts/rhea/README.md) | installing rhea: NixOS ISO, dual boot with Windows, Secure Boot |
| [`hosts/thea/README.md`](hosts/thea/README.md) | installing thea from the Omarchy live USB |
| [`docs/hetzner-servers.md`](docs/hetzner-servers.md) | adding, installing and updating Hetzner servers |
| [`hosts/xraya/README.md`](hosts/xraya/README.md) | xraya: proxy clients, websites, deploys, reinstalling |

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
| **rhea** | AMD + NVIDIA RTX 4080 Super desktop | home | main workstation: COSMIC, Docker with GPU, Steam, Secure Boot | installed |
| **thea** | ASUS Zenbook A16, Snapdragon X2 (aarch64) | home / roaming | laptop workstation: COSMIC, Docker | installed |
| **gaia** | MacBook Pro 16" 2019 (T2) | home (other router) | headless Docker server | prepared, not installed |
| **xraya** | Hetzner Cloud x86 | Helsinki (hel1) | xray proxy + public web front (Caddy), Seafile for now | installed |
| **anthea** | Hetzner Cloud | Helsinki, private network | Headscale (mesh VPN control server) | planned |
| **freya** | Hetzner Cloud | Helsinki, private network | Seafile, files in a HEL1 Object Storage bucket | planned |

Roles (`modules/nixos/roles/`): every host gets `common` (users, SSH, sops, locale). Workstations add
`desktop` (GUI, xray client, Home Manager apps); single-purpose servers add `minimal` (no Home Manager,
dev tools or docs). Each host's own parts are in `hosts/<name>/default.nix`.

### Network

```mermaid
flowchart TB
    internet(("internet"))

    subgraph home["Home"]
        rhea["rhea<br/>desktop"]
        thea["thea<br/>laptop"]
        gaia["gaia<br/>Docker server<br/>(LAN only)"]
    end

    subgraph hetzner["Hetzner, Helsinki"]
        subgraph xraya["xraya: the only public entry point"]
            xray["xray REALITY<br/>:443 IPv4 + IPv6"]
            caddy["Caddy<br/>:80, local :8443"]
            seafile_now["Seafile (for now)<br/>Podman"]
            redirects["iztiev.dev<br/>redirects to GitHub"]
        end
        subgraph private["private network"]
            anthea["anthea (planned)<br/>Headscale"]
            freya["freya (planned)<br/>Seafile"]
        end
        bucket[("HEL1 Object Storage<br/>bucket (planned)")]
    end

    storagebox[("Storage Box, FSN1/NBG1<br/>backups (planned)")]

    rhea -- "xray client<br/>SOCKS :10808" --> xray
    thea -- "xray client" --> xray
    internet -- "443" --> xray
    internet -- "80" --> caddy
    xray -- "proxy clients" --> internet
    xray -- "everything else<br/>(PROXY header)" --> caddy
    caddy -- "Seafile domain" --> seafile_now
    caddy -- "iztiev.dev" --> redirects
    caddy -. "private IP" .-> anthea
    caddy -. "private IP" .-> freya
    freya -.-> bucket
    freya -. "restic" .-> storagebox
```

Dashed lines are planned.

- **xraya is the only public entry point.** A site is served by pointing its DNS (A and AAAA) at xraya
  and adding a Caddy virtual host; the services behind it stay on private IPs.
- **Workstations** reach the outside through xraya's proxy for everything except local and
  regional domains (routing rules in `modules/nixos/services/xray.nix`).
- The machines log into each other by name (`ssh gaia`, `ssh xraya`), each with its own key
  (`keys/users/`); host keys are pinned (`keys/hosts/`).

### Deploying

| What | How |
|---|---|
| A workstation, on itself | `rebuild` (alias for `nixos-rebuild switch --flake ~/nixos --sudo`) |
| A workstation, fresh install | `install.sh` from a NixOS USB (`bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)`) |
| A Hetzner server, install or update | `./deploy-hetzner.sh <host>`, `nixos-rebuild --target-host` (see [`docs/hetzner-servers.md`](docs/hetzner-servers.md)) |
| xraya, changes and proxy clients | `./xraya.sh deploy`, `./xraya.sh add/remove <name>` (see [`hosts/xraya/README.md`](hosts/xraya/README.md)) |

Servers hold no copy of this repo: a workstation evaluates the config and the server builds and
activates it. Every build records its commit: `nixos-version --configuration-revision`.

### Planned

- **anthea:** Headscale behind xraya's Caddy. Its relay (DERP) also needs UDP 3478, which Caddy can't
  forward: anthea's own public IP or a forward on xraya.
- **freya:** Seafile moves off xraya and stores files in a HEL1 bucket (once Hetzner's HEL1 Object
  Storage takes new buckets again); xraya's Caddy proxies to it over the private network.
- **Backups for freya:** restic to a Hetzner Storage Box in FSN1/NBG1 (another datacenter): MariaDB
  dump + the bucket, box snapshots on top.
