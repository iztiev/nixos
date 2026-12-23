# xraya — xray VLESS/REALITY server

Hetzner Cloud x86 server. It runs the proxy that rhea, thea and the phone
connect through, with the Seafile site `drive.iztiev.dev` (served by freya) as
the website it hides behind. It took over the
proxy from the earlier anthea (now a new server running Headscale) with the
same identity (REALITY key, client UUIDs, domain), so clients didn't change.

The machine has no copy of this repo: a workstation evaluates the config and
xraya builds and activates it. Everything below is run **from `~/nixos` on
rhea or thea** (the same on both, x86 or ARM), unless it says "on xraya".

---

## How it works

```
               :443  xray (REALITY) ── proxy clients ──> internet
                       │
                       └─ everything else, with a PROXY header ──> 127.0.0.1:8443
                                                                     Caddy (TLS)
                                                                       │
                                                       private network, 10.0.0.3:8000
                                                              freya: Seafile (Podman)
               :80   Caddy: Let's Encrypt HTTP-01, redirect to https
```

A client with a valid UUID and shortId is proxied. Anyone else (a browser, a
scanner) gets the real Seafile site (`drive.iztiev.dev`) with a real certificate, so the domain
looks like an ordinary website.

| Part | Runs as | Defined in |
|---|---|---|
| xray | NixOS service `xray`, throwaway user (DynamicUser), may bind 443 | `modules/nixos/services/xray-server.nix` |
| Caddy | NixOS service `caddy`, user `caddy` | `modules/nixos/services/web-front.nix` |
| Seafile | on freya ([`hosts/freya/README.md`](../freya/README.md)) | `modules/nixos/services/seafile-server.nix` |

Location: Helsinki (hel1), with an IPv4 and an IPv6 address and one in the
Hetzner private network (10.0.0.4). Open ports: 22 (SSH), 80, 443, on IPv4 and IPv6, and UDP 41641 for the
mesh VPN: xraya is `xraya.ts.iztiev.dev` there, a `tag:server` ([`docs/mesh-vpn.md`](../../docs/mesh-vpn.md)). Data: only Caddy's
certificates in `/var/lib/caddy`.

The system is minimal (`roles.minimal`): no Home Manager, development tools,
docs, fonts or nixpkgs copy.

## Web front

xraya is the fleet's door to the web. xray hands every connection that isn't
a proxy client, for any domain, to Caddy, so a site is served from here by
pointing its DNS A record at xraya and adding a virtual host in
`hosts/xraya/default.nix` (`services.caddy.virtualHosts`). Caddy gets the
certificate by itself (HTTP-01 on port 80) once DNS points here.

Currently:

| Site | What |
|---|---|
| `drive.iztiev.dev` (the `domain` secret) | Seafile on freya (10.0.0.3:8000), the REALITY cover site |
| `books.iztiev.dev` | Kavita on hestia (10.0.0.5:5000) |
| `iztiev.dev` | `/nixos/install.sh` → install.sh on GitHub, `/nixos` → this repo, else 404 |

Services on other servers are proxied over the Hetzner private network, so
those servers serve nothing on the internet themselves: Seafile on freya
(`services.web-front.seafileUpstream`), Kavita on hestia. anthea, Headscale, has its own public IP instead.

## Files

```
hosts/xraya/
  default.nix                 # host: boot, network, which services
  disko.nix                   # disk layout (/dev/sda: BIOS boot + ESP + ext4)
  hardware-configuration.nix  # generated at install
  xray-clients.nix            # client names (managed by scripts/xraya.sh)
secrets/hosts/xraya.yaml      # sops: admin key + xraya's host key
secrets/hostkeys/xraya.yaml   # sops, admin only: xraya's SSH host key, reused on reinstall
scripts/xraya.sh              # proxy clients
scripts/rebuild.sh            # deploys (xraya.sh add/remove use it too)
scripts/install.sh            # (re)install from scratch
```

Secrets in `secrets/hosts/xraya.yaml`:

| Key | What |
|---|---|
| `domain` | the site's domain = REALITY serverName (kept out of the repo) |
| `acme-email` | Let's Encrypt account email |
| `xray-reality-private-key`, `xray-reality-public-key` | the server's x25519 pair (public half goes into share links) |
| `xray-client-<name>-id`, `xray-client-<name>-short-id` | one pair per client |

Look at or edit them with `sops secrets/hosts/xraya.yaml` (needs the admin key
in `~/.config/sops/age/keys.txt`).

---

## Clients

```bash
./scripts/xraya.sh list                # names
./scripts/xraya.sh add mom-phone       # new client, live on xraya, prints the vless:// link
./scripts/xraya.sh link mom-phone      # print the link again
./scripts/xraya.sh link mom-phone --qr # as a QR code for phone apps
./scripts/xraya.sh remove pixel        # revoke (asks first)
```

`add` and `remove` do the whole job: change `hosts/xraya/xray-clients.nix`
and the sops file, commit just those two, deploy (one sudo password prompt for
iztiev on xraya) and push. They refuse to start with other uncommitted
changes, so nothing unrelated slips into that commit. If the deploy fails, the
commit stays local: fix it, then `./scripts/rebuild.sh xraya && git push`.

The link is a credential: send it privately, and `clear` the terminal after
showing a QR code.

**A NixOS workstation as a client** (`services.xray-custom`, enabled by
`roles.desktop`): put its values into `secrets/hosts/<host>.yaml`:
`vless-id`, `vless-short-id`, `vless-public-key` (all three readable from the
`link` output: the UUID before `@`, `sid=`, `pbk=`) and `vless-email` (any
label). The server's address and port come from `secrets/workstation.yaml`.

## Deploying changes

Any change to xraya (its host files, the modules above, flake inputs):

```bash
git commit ...                 # deploy refuses uncommitted changes
./scripts/rebuild.sh xraya     # asks for iztiev's sudo password on xraya
git push
```

It evaluates the config here, builds it on xraya (packages come from
cache.nixos.org there) and activates it; only changed services restart. The prompt reads
`[sudo] password for xraya:`: that is the host name, the password is
iztiev's. `deploy --dirty` deploys uncommitted changes in an emergency.

Which commit is running:

```bash
ssh xraya nixos-version --configuration-revision
```

Security updates: after `nix flake update` on a workstation (and a commit),
deploy xraya too.

### Rolling back

```bash
nixos-rebuild switch --rollback --target-host xraya --sudo --ask-sudo-password
```

Or pick an older generation in GRUB from the Hetzner Console (Console button,
then reboot).

---

## Checking on it

All read-only, as iztiev:

```bash
ssh xraya systemctl status xray caddy
ssh xraya systemctl --failed
ssh xraya journalctl -u xray -n 50          # proxy
ssh xraya journalctl -u caddy -n 50         # certificates, site
ssh xraya curl -sI http://10.0.0.3:8000     # Seafile on freya answers (302 to login)
ssh xraya tailscale status                  # in the mesh VPN
```

Through the proxy, from rhea or thea:

```bash
curl -x socks5h://127.0.0.1:10808 https://ifconfig.me   # prints xraya's IP
```

Restart something (on xraya): `sudo systemctl restart xray` (or `caddy`).

## Seafile

Seafile runs on freya: [`hosts/freya/README.md`](../freya/README.md). xraya
only forwards its site there.

---

## Reinstalling from scratch

NixOS xraya allows no root login, and Hetzner's `id_hetzner` key works only on
Hetzner's own systems. So:

1. Hetzner Console: **Rescue** (with your `id_hetzner` key) and **Reboot**,
   or **Rebuild** with Ubuntu (same key).
2. Install:
   ```bash
   ./scripts/install.sh xraya
   ```
   It takes the IP from the SSH config (`Host xraya`), logs in as root with
   `~/.ssh/id_hetzner` (passphrase asked once), asks for `WIPE` and builds the
   system on the server, in the installer.
   `./scripts/install.sh --kexec-only xraya` only boots the installer and
   shows the disks, without writing anything.
3. **Same host key as before** (stored in `secrets/hostkeys/xraya.yaml`,
   admin key only): nothing in the repo changes, workstations keep trusting
   xraya, `ssh xraya` just works. The script says so at the end.
   **First install, or `--new-host-key`:** a new key is made and stored,
   `.sops.yaml` gets its recipient and the secrets are re-encrypted. Commit
   and push what it lists, then `rebuild` rhea and thea.

## Moving to another IP

1. `HostName` in `modules/home-manager/ssh/files/config`, rebuild workstations.
2. The IPv6 address in `hosts/xraya/default.nix` (`10-wan`): Hetzner assigns
   it per server, it isn't picked up automatically. Deploy.
3. Point the domains' DNS records at the new addresses: A (IPv4) and AAAA
   (IPv6), for every site in [Web front](#web-front). Clients use the domain,
   so nothing else changes.
