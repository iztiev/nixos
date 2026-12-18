# Backups

Servers back up nightly (03:00 ± 30 min) with restic to one Hetzner Storage Box in Falkenstein,
away from the Helsinki servers: `u756726.your-storagebox.de`, SFTP on port 23. The module is
`modules/nixos/services/backup.nix` (`services.backup-custom`).

| Host | Sub-account | Base directory | What |
|---|---|---|---|
| anthea | `u756726-sub1` | `anthea` | Headscale's database, restored automatically on reinstall |

## How it's protected

- **One sub-account per host**, locked to its own directory and logging in with the host's own SSH
  key (`secrets/hosts/<host>.yaml`: `backup-ssh-key`). A host can't read or delete another host's
  backups.
- **Encrypted** by restic with the host's `restic-password` (same file). Without it the backups are
  unreadable: it is only in sops, so the admin age key is what makes them recoverable.
- **Box snapshots**, daily, the last 10 kept, taken by the box itself: a host can't touch them.
  They cover a repository that was damaged or deleted, e.g. from a compromised host.
- **restic's own history:** 7 daily, 5 weekly, 12 monthly snapshots (pruned after each backup).

The main account (Hetzner Console, the `id_hetzner` key) is only for administration.

## Adding a host

1. **Hetzner Console:** Storage Box → Sub-accounts → create one with base directory `<host>` and
   SSH support on. Note its username and password (password manager; needed once, below).
2. **Its key and restic password**, generated straight into its sops file (from `~/nixos`):
   ```bash
   T=$(mktemp -d); ssh-keygen -q -t ed25519 -N "" -C "backup@<host>" -f "$T/key"
   python3 -c 'import json,sys; print(json.dumps(open(sys.argv[1]).read()))' "$T/key" \
     | sops set --value-stdin secrets/hosts/<host>.yaml '["backup-ssh-key"]'
   python3 -c 'import json,secrets; print(json.dumps(secrets.token_urlsafe(32)))' \
     | sops set --value-stdin secrets/hosts/<host>.yaml '["restic-password"]'
   cp "$T/key.pub" keys/backup/<host>.pub; rm -rf "$T"
   ```
3. **Install the public key on the sub-account** (asks for the sub-account's password):
   ```bash
   ssh-copy-id -f -i keys/backup/<host>.pub -p 23 -s <sub-account>@u756726.your-storagebox.de
   ```
4. **The host:** `services.backup-custom = { enable = true; user = "<sub-account>"; };` plus what to
   back up: `services.backup-custom.paths`, and `prepareCommand` for a consistent copy of a database.
   Deploy. The repository is created on the first run.

## On a host

As root: `restic-backup` is restic with the host's repository and password.

```bash
sudo systemctl start restic-backups-storagebox   # back up now
sudo journalctl -u restic-backups-storagebox     # how the last runs went
sudo restic-backup snapshots
sudo restic-backup restore latest --target /tmp/restore
```

## anthea: Headscale

Each night `sqlite3 .backup` copies the live database to `/var/backup/headscale/db.sqlite`, which
restic uploads. On a fresh install (no `/var/lib/headscale/db.sqlite`), `headscale-restore.service`
puts the latest copy in place before Headscale starts, so every machine stays registered.

- No repository or no snapshot yet (the very first install): Headscale starts empty.
- The box unreachable or the password wrong: the restore fails and Headscale doesn't start, rather
  than start empty and have that backed up over the real database. Fix the cause and reboot, or
  start empty on purpose: `sudo -u headscale touch /var/lib/headscale/db.sqlite`.
- Restoring over a running server (e.g. an older state): `sudo systemctl stop headscale`,
  `sudo rm /var/lib/headscale/db.sqlite*`, `sudo systemctl restart headscale-restore`,
  `sudo systemctl start headscale`.
