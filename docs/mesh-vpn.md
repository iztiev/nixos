# Mesh VPN

The machines are linked in one private network, from wherever they are: the stock Tailscale client
on each machine, logged into our own control server, Headscale on anthea
([`hosts/anthea/README.md`](../hosts/anthea/README.md)), instead of Tailscale's.

| Machine | Name in the mesh | Belongs to |
|---|---|---|
| rhea | `rhea.ts.iztiev.dev` | user iztiev |
| thea | `thea.ts.iztiev.dev` | user iztiev |
| xraya | `xraya.ts.iztiev.dev` | `tag:server` |
| gaia | `gaia.ts.iztiev.dev` (joins when installed) | `tag:server` |

anthea runs the control server and isn't a member itself: it is managed over public SSH, so a
broken mesh can't lock out the machine that fixes it.

## How it works

- **Connections** are direct wherever NAT allows (e.g. rhea ↔ thea at home go over the LAN).
  Otherwise they go through anthea's relay (DERP) over HTTPS on 443, which works even where UDP
  is blocked. anthea also answers STUN (UDP 3478), which machines use to find direct paths.
- **Names:** `<host>.ts.iztiev.dev`, resolved only inside the mesh (MagicDNS); the short name works
  too (`ssh thea`, `ping gaia`). Machines need systemd-resolved for this: only `ts.iztiev.dev`
  goes to Tailscale, everything else to the network's DNS as before. The control server itself is
  `tailscale.iztiev.dev` (public DNS), deliberately outside `ts.iztiev.dev`.
- **Who may reach whom** is anthea's policy (`hosts/anthea/default.nix`): iztiev's machines reach
  everything; servers (`tag:server`) reach each other, not the workstations. Each machine's
  firewall trusts the `tailscale0` interface, so the policy is the only gate.
- **xraya's proxy clients** can't reach the mesh: xray blocks `geoip:private`, which covers the
  mesh's addresses (100.64.0.0/10, fd7a:115c:a1e0::/48).
- **SSH over the mesh:** `ssh gaia.ts.iztiev.dev` from anywhere, with the same user, key and pinned
  host key as `ssh gaia` (`modules/home-manager/ssh/files/config`, `roles/common.nix`).

The client side is `modules/nixos/services/tailnet.nix` (`services.tailnet`); a host turns it on
with `services.tailnet.enable = true`, servers add `tags = [ "tag:server" ]`.

## Identity and keys

Each machine has two keys in `secrets/hosts/<host>.yaml`, made by `./hetzner/anthea.sh key <host>`:

| Secret | What | Lifetime |
|---|---|---|
| `tailscale-machine-key` | the machine's identity in the mesh: Headscale knows it by this key | made once, kept forever |
| `tailscale-auth-key` | a reusable pre-auth key: lets the machine log in | 50 years; `key` again replaces it and revokes the old one |

Tailscale normally makes up its machine key itself, in `/var/lib/tailscale`, which a reinstall
wipes: the machine would come back as a new one (`rhea-1`, another IP). Here the key from sops is
put in place before tailscaled starts, so **a reinstalled machine is the same machine**: same
name, same IPs, nothing to do on anthea. The pre-auth key logs it in on first boot.

## Managing it

From `~/nixos` on rhea or thea:

```bash
./hetzner/anthea.sh nodes            # members: name, IPs, online, tags
./hetzner/anthea.sh key <host>       # a machine's keys (once per machine)
./hetzner/anthea.sh remove <host>    # take a machine out (asks first)
```

### Adding a machine

1. If it has no `secrets/hosts/<host>.yaml` rule in `.sops.yaml` yet, add one (see the existing
   ones).
2. In `hosts/<host>/default.nix`: `services.tailnet.enable = true;` (plus
   `tags = [ "tag:server" ]` for a server).
3. `./hetzner/anthea.sh key <host>`, commit, then rebuild or install the machine. It joins by
   itself as `<host>.ts.iztiev.dev`.

### Reinstalling a machine

Nothing to do: it comes back with its name and IPs.

### Removing a machine

`./hetzner/anthea.sh remove <host>`, then take `services.tailnet` out of its config. To revoke its
pre-auth key as well: `ssh anthea headscale preauthkeys list`, then
`ssh anthea headscale preauthkeys expire --id <id>`.

## Checking it

On a member:

```bash
tailscale status                     # the members it sees
tailscale netcheck                   # UDP works? nearest relay: anthea
tailscale ping thea                  # "via <ip>:<port>" = direct, "via DERP(anthea)" = relayed
resolvectl domain tailscale0         # ts.iztiev.dev routed to Tailscale
```

## Troubleshooting

| Symptom | Look at | Fix |
|---|---|---|
| Machine not in `nodes` | `journalctl -u tailscaled-autoconnect -b` on it | `sudo systemctl restart tailscaled-autoconnect`; if the key is rejected: `./hetzner/anthea.sh key <host>`, commit, rebuild |
| `tailscale status`: logged out | the same | the same |
| `*.ts.iztiev.dev` doesn't resolve | `resolvectl domain tailscale0` | `sudo systemctl restart tailscaled` |
| Always relayed | `tailscale netcheck` (UDP: false) | expected where UDP is blocked; the relay over 443 is the fallback |
| Nothing connects | `curl https://tailscale.iztiev.dev/health` | anthea is down: `ssh anthea systemctl status headscale` |
