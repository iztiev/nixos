# Hetzner servers

Hetzner Cloud servers are installed and updated from any workstation (rhea or thea, x86 or ARM:
the server builds its own system). They keep no copy of this repo and allow no root login.

## Adding a new server

1. **Hetzner Console:** create the server (Helsinki, x86 Cloud type) with the **`id_hetzner`** SSH
   key and any image (Ubuntu). Attach it to the private network. Note its IPv4 and IPv6 address.
2. **SSH config** (`modules/home-manager/ssh/files/config`): add the host by name, next to xraya,
   and add it to the `Host rhea thea gaia xraya anthea freya hestia *.ts.iztiev.dev` line so iztiev's keys are
   used:
   ```
   Host <name>
     HostName <IPv4>
     HostKeyAlias <name>
   ```
   Then `rebuild` the workstation.
3. **`hosts/<name>/`**, copied from `hosts/xraya/` and trimmed:
   - `default.nix`: `networking.hostName`, `roles.minimal.enable = true`, GRUB as on xraya, the
     network (`10-wan` with its IPv6 address, `20-private`), the services it runs
   - `disko.nix`: as on xraya (`/dev/sda`)
   - `hardware-configuration.nix`: the placeholder (with the word PLACEHOLDER), replaced at install
4. **`flake.nix`:** add the name to the `genAttrs [ ... ]` list.
5. **`.sops.yaml`:** a placeholder recipient `&<name>`, which the install replaces with the real
   host key, added to the `common.yaml` rule. For secrets of its own, also a rule for
   `secrets/hosts/<name>.yaml`, then create the file with `sops secrets/hosts/<name>.yaml`.
   ```bash
   age-keygen -pq=false 2>&1 >/dev/null | sed -n 's/^Public key: //p'   # a throwaway recipient
   sops updatekeys -y secrets/common.yaml
   ```
6. **Optional, the mesh VPN:** `services.tailnet = { enable = true; tags = [ "tag:server" ]; };`,
   then `./scripts/anthea.sh key <name>` ([`mesh-vpn.md`](mesh-vpn.md)). **Backups:**
   [`backups.md`](backups.md).
7. Commit, then install ([Installing or reinstalling](#installing-or-reinstalling)).

## Installing or reinstalling

```bash
./scripts/install.sh <name>               # wipes the disk and installs
./scripts/install.sh --kexec-only <name>  # only boots the installer and shows the disks
```

The server must run a Hetzner system that lets root in with `id_hetzner`: a fresh server, **Rescue**
(Console → Rescue → enable with `id_hetzner`, then Reboot) or **Rebuild** with Ubuntu. The script
takes the address from the SSH config, asks for `id_hetzner`'s passphrase once and for `WIPE`, then
builds and installs on the server.

- **First install:** it creates the server's SSH host key and keeps it, encrypted for the admin key
  only, in `secrets/hostkeys/<name>.yaml`. It puts the key's recipient in `.sops.yaml`,
  re-encrypts the secrets and writes `keys/hosts/<name>.pub`. Commit and push what it lists, then
  `rebuild` rhea and thea so they trust the new host key.
- **Reinstall:** it reuses the stored host key, so nothing in the repo changes and nothing needs a
  rebuild. `--new-host-key` makes a new one on purpose.

## Updating a server

```bash
./scripts/rebuild.sh <name>                 # build on the server and switch
./scripts/rebuild.sh <name> --dirty         # with uncommitted changes (emergencies)
./scripts/rebuild.sh <name> boot            # or test, dry-activate; more options go to nixos-rebuild
```

The config is evaluated here and built on the server; the prompt `[sudo] password for <name>` wants
iztiev's password. It works the same for gaia, thea and rhea (from another machine), and those then
get their `~/nixos` pulled to the deployed commit, once it's pushed. It refuses uncommitted changes: the build records the commit, and
`ssh <name> nixos-version --configuration-revision` shows which one runs.
