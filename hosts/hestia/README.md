# hestia: apps (Kavita)

Hetzner Cloud x86 server in Helsinki for web apps, reached only through xraya's Caddy over the
private network. For now Kavita, a reading server whose books are the Seafile library **"Books"** on
freya (`modules/nixos/services/kavita-server.nix`). Its config is `hosts/hestia/default.nix`; adding
and installing a Hetzner server is in [`docs/hetzner-servers.md`](../../docs/hetzner-servers.md).

## Kavita

- **Books:** put EPUBs (or PDFs) into the Seafile library "Books", **in a folder per author**:
  `Books/<Author>/<Title>.epub`. Kavita skips files lying at the top of the library. The Seafile
  client on hestia keeps the library in `/var/lib/kavita-books/Books` (within about 30 s), and Kavita
  watches that folder, so a new book shows up by itself. A fresh install sets up Kavita's library
  and folder watching; if one is ever missed, *Scan* in the library's menu.
- **Logins:** Kavita's own accounts, by **username**: the admin is `iztiev`, with the password
  `kavita-admin-password` from `secrets/hosts/hestia.yaml` (email: the Seafile account's). A fresh
  Kavita lets whoever comes first register the admin, so the `kavita-admin` service registers it at
  once from the secrets. **Set the password before xraya publishes the site** (`books.iztiev.dev`):
  ```bash
  sops secrets/hosts/hestia.yaml          # kavita-admin-password: <the password>, at least 6 characters
  ```
  It is only used to create the admin; change it later in Kavita's settings (the secret then just
  goes stale). Other users: invite them from Kavita's *Users* settings.
- **State:** `/var/lib/kavita` (database, covers). With `backup = true` the database is backed up
  nightly and put back by itself on a reinstall ([`docs/backups.md`](../../docs/backups.md)).

Checking it, on hestia:

```bash
systemctl status kavita kavita-seafile kavita-seafile-books
sudo -u kavita seaf-cli status -c /var/lib/kavita-books/ccnet
```
