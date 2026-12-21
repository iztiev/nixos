# freya: Seafile

Hetzner Cloud x86 server in Helsinki running Seafile **Pro** 13, free without a license for up to
three users. Its config is `hosts/freya/default.nix` and `modules/nixos/services/seafile-server.nix`;
the rest of the fleet is described in the [main README](../../README.md).

```
internet ──> xraya :443 xray ──> Caddy ──> private network ──> freya 10.0.0.3:8000 ──> Seafile
                                                                  ├─ MariaDB, Redis (Podman)
                                                                  └─ files: S3 buckets (HEL1)
```

freya serves nothing on the internet: xraya's Caddy forwards the Seafile site (the `domain` secret)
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
| Secrets | `secrets/hosts/freya.yaml`: `domain`, `seafile-*` (DB passwords, JWT key, first admin login, S3 access key and secret key), `backup-ssh-key`, `restic-password` |

Full-text search is off (no Elasticsearch: 2 GB of RAM for one user); file names are still
searchable. Seafile writes its own `seafevents.conf` on the first start; `seafile-search-off`
(a path unit) switches indexing off there as soon as it appears and restarts Seafile once its
setup is done, so a fresh install needs nothing by hand.

The admin account is `seafile-admin-email` / `seafile-admin-password` from the secrets, used only
when Seafile starts on an empty data folder; change the password in Seafile itself afterwards.

## Backups

Nightly to the Storage Box as `u756726-sub2`: the three databases, the config and seahub-data, not
the files (they are in S3). How and how to restore: [`docs/backups.md`](../../docs/backups.md#freya-seafile).

## Checking on it

```bash
ssh freya sudo podman ps                                # seafile, seafile-db, seafile-redis
ssh freya systemctl status podman-seafile podman-seafile-db podman-seafile-redis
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

A reinstall reuses freya's host key (`secrets/hostkeys/freya.yaml`). Seafile then starts empty:
restore the database and config from the backup ([`docs/backups.md`](../../docs/backups.md#freya-seafile));
the files are still in the buckets.
