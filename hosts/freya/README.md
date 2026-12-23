# freya: Seafile

Hetzner Cloud x86 server in Helsinki running Seafile **Pro** 13, free without a license for up to
three users. Its config is `hosts/freya/default.nix` and `modules/nixos/services/seafile-server.nix`;
the rest of the fleet is described in the [main README](../../README.md).

```
internet ──> xraya :443 xray ──> Caddy ──> private network ──> freya 10.0.0.3:8000 ──> Seafile
                                                                  ├─ MariaDB, Redis, SeaSearch (Podman)
                                                                  └─ files: S3 buckets (HEL1)
```

freya serves nothing on the internet: xraya's Caddy forwards the Seafile site, `drive.iztiev.dev` (the `domain` secret),
to it over the Hetzner private network (`services.web-front` on xraya). Port 8000 is open only on
the private interface.

| | |
|---|---|
| Public IP | 157.180.123.29, 2a01:4f9:c013:6b92::1 (SSH, updates, S3) |
| Private IP | 10.0.0.3 (xraya 10.0.0.4, anthea 10.0.0.2) |
| SSH | `ssh freya` (iztiev, each machine's own key) |

## Where things are

| What | Where |
|---|---|
| Files | Hetzner Object Storage, Helsinki: `iztiev-seafile-commit`, `iztiev-seafile-fs`, `iztiev-seafile-blocks` (private) |
| Database | `/var/lib/seafile/mysql` (MariaDB container) |
| Config, logs, avatars | `/var/lib/seafile/data` (`/shared` in the container) |
| Search index | `/var/lib/seafile/seasearch` (SeaSearch container) |
| Secrets | `secrets/hosts/freya.yaml`: `domain`, `seafile-*` (DB passwords, JWT key, first admin login, S3 access key and secret key), `seasearch-admin-password`, `backup-ssh-key`, `restic-password` |

**Search:** full-text, with SeaSearch (a light engine; Elasticsearch alone would want 2 GB of RAM)
in its own container, the index in `/var/lib/seafile/seasearch`. File contents of text, Office and
PDF files are indexed every 10 minutes. Seafile has no environment variables for this: its settings
go into `seafevents.conf`, which Seafile writes itself on the first start. `seafile-search-config`
(a path unit) sets them there as soon as the file appears and restarts Seafile once its setup is
done, and they are checked again before every start, so nothing is done by hand. To rebuild the
index: `sudo podman exec seafile /opt/seafile/seafile-server-latest/pro/pro.py search --clear`,
then `... search --update`.

The admin account is `seafile-admin-email` / `seafile-admin-password` from the secrets, used only
when Seafile starts on an empty data folder; change the password in Seafile itself afterwards.

## Backups

Nightly to the Storage Box as `u756726-sub2`: the three databases, the config and seahub-data, not
the files (they are in S3). Restored automatically on a reinstall: [`docs/backups.md`](../../docs/backups.md#freya-seafile).

## Checking on it

```bash
ssh freya sudo podman ps                                # seafile, -db, -redis, -seasearch
ssh freya systemctl status podman-seafile podman-seafile-db podman-seafile-redis podman-seafile-seasearch
ssh freya journalctl -u podman-seafile -n 50
ssh xraya curl -sI http://10.0.0.3:8000                 # reachable from xraya (302 to login)
ssh freya sudo systemctl start restic-backups-storagebox # back up now
```

Container images are pulled by tag (`seafile-pro-mc:13.0-latest`, `mariadb:10.11`,
`redis:7-alpine`). To update Seafile (on freya):

```bash
sudo podman pull docker.io/seafileltd/seafile-pro-mc:13.0-latest
sudo systemctl restart podman-seafile
```

## Deploying, reinstalling

```bash
./scripts/rebuild.sh freya          # asks for iztiev's sudo password on freya
./scripts/install.sh freya          # (re)install: Rescue or Ubuntu first, see docs/hetzner-servers.md
```

A reinstall reuses freya's host key (`secrets/hostkeys/freya.yaml`) and restores Seafile by
itself before its first start: databases, config and seahub-data from the latest backup, the files
still in the buckets ([`docs/backups.md`](../../docs/backups.md#freya-seafile)).
