# hestia: apps (Kavita)

Hetzner Cloud x86 server in Helsinki for web apps, reached only through xraya's Caddy over the
private network. For now Kavita, a reading server whose books are the Seafile library **"Books"** on
freya (`modules/nixos/services/kavita-server.nix`). Its config is `hosts/hestia/default.nix`; adding
and installing a Hetzner server is in [`docs/hetzner-servers.md`](../../docs/hetzner-servers.md).

## Kavita

- **Books:** put EPUBs (or comics, PDFs) into the Seafile library "Books" (created by hestia if it
  doesn't exist). The Seafile client on hestia keeps it in `/var/lib/kavita-books/Books`, and Kavita
  reads that folder. In Kavita, add a library with that folder once; new books show up at its next
  scan (Kavita scans daily, or *Scan* in the library's menu).
- **Logins:** Kavita's own accounts. **A fresh Kavita lets whoever opens it first create the admin**,
  so the site is published only after that, from a workstation through an SSH tunnel:
  ```bash
  ssh -L 5000:10.0.0.5:5000 hestia     # then open http://localhost:5000 and register the admin
  ```
- **State:** `/var/lib/kavita` (database, covers). With `backup = true` the database is backed up
  nightly and put back by itself on a reinstall ([`docs/backups.md`](../../docs/backups.md)).

Checking it, on hestia:

```bash
systemctl status kavita kavita-seafile kavita-seafile-books
sudo -u kavita seaf-cli status -c /var/lib/kavita-books/ccnet
```
