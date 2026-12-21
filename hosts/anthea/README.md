# anthea — Headscale, the mesh VPN's control server

Hetzner Cloud x86 server. It runs Headscale at `https://tailscale.iztiev.dev`: the control server
of the fleet's mesh VPN, with its relay and STUN ([`docs/mesh-vpn.md`](../../docs/mesh-vpn.md)).
On its own public IP, not behind xraya, so the mesh doesn't depend on xraya. anthea isn't a member
of the mesh itself.

The machine has no copy of this repo: a workstation evaluates the config and anthea builds and
activates it. Everything below is run **from `~/nixos` on rhea or thea**, unless it says "on
anthea".

---

## How it works

| Port | What |
|---|---|
| TCP 443 | Headscale (control plane) and its relay (DERP), with its own Let's Encrypt certificate |
| TCP 80 | Let's Encrypt HTTP-01 for `tailscale.iztiev.dev` |
| UDP 3478 | STUN: machines find their public address, for direct connections |
| TCP 22 | SSH |

Addresses: 2.29.213.76 and 2a01:4f9:c015:ff0e::1; DNS `tailscale.iztiev.dev` (A and AAAA) points
here. The system is minimal (`roles.minimal`).

| Part | Defined in |
|---|---|
| Headscale, relay, policy, DNS | `modules/nixos/services/headscale-server.nix`, settings in `default.nix` |
| User `iztiev`, created if missing (`headscale-users.service`) | the same (`users`) |
| Nightly backup of the database, restore on reinstall | `modules/nixos/services/backup.nix`, [`docs/backups.md`](../../docs/backups.md) |

Secrets in `secrets/hosts/anthea.yaml`: `headscale-noise-private-key` (the server's identity:
changing it would make every machine log in again), `headscale-derp-private-key` (the relay's),
`backup-ssh-key` and `restic-password` (backups).

What isn't in the repo is Headscale's database, `/var/lib/headscale/db.sqlite`: the members, their
IPs, pre-auth keys. It is backed up nightly to the Storage Box and restored by itself on a
reinstall.

## Managing the mesh

```bash
./scripts/anthea.sh nodes            # members
./scripts/anthea.sh key <host>       # a machine's keys to join
./scripts/anthea.sh remove <host>    # take a machine out
```

Or Headscale's CLI directly: iztiev is in the `headscale` group, so no sudo:
`ssh anthea headscale users list`, `nodes list`, `preauthkeys list`.

Who may reach whom (the policy), the name suffix (`ts.iztiev.dev`) and the users are in
`default.nix`.

## Deploying changes

```bash
git commit ...
./scripts/rebuild.sh anthea          # asks for iztiev's sudo password on anthea
```

Headscale is pinned by `flake.lock`. Before an upgrade across minor versions (0.29 → 0.30
migrates the database irreversibly), back up first:
`ssh -t anthea sudo systemctl start restic-backups-storagebox`.

## Checking on it

```bash
curl https://tailscale.iztiev.dev/health                 # {"status":"pass"}
ssh anthea systemctl status headscale headscale-users
ssh anthea journalctl -u headscale -n 50
ssh -t anthea sudo restic-backup snapshots              # the nightly backups
ssh anthea systemctl list-timers restic-backups-storagebox
```

## Reinstalling from scratch

1. Hetzner Console: Rescue with the `id_hetzner` key, or a Rebuild with Ubuntu.
2. `./scripts/install.sh anthea` (asks to type WIPE). It reuses anthea's host key from
   `secrets/hostkeys/anthea.yaml`, so nothing in the repo changes.
3. On first boot `headscale-restore` puts the latest backup of the database in place before
   Headscale starts: every machine stays in the mesh. Check:
   `ssh -t anthea sudo journalctl -u headscale-restore` ("Restored ... from snapshot ...").

If the Storage Box can't be reached at that moment, Headscale doesn't start (rather than start
empty and back that up over the real database): see [`docs/backups.md`](../../docs/backups.md).
