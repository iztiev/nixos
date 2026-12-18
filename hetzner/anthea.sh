#!/usr/bin/env bash
# Manage the mesh VPN on anthea's Headscale (modules/nixos/services/
# headscale-server.nix; the machines' side is tailnet.nix), from this repo on a
# workstation.
#
#   ./hetzner/anthea.sh nodes            machines in the mesh: IPs, online, tags
#   ./hetzner/anthea.sh key <host>       <host>'s keys to join (once per machine;
#                                        again only to replace its pre-auth key)
#   ./hetzner/anthea.sh remove <host>    take <host> out of the mesh (asks first)
#
# key: stores <host>'s two keys in secrets/hosts/<host>.yaml, never shown:
#   tailscale-machine-key   its identity in the mesh, made once and then kept:
#                           a reinstalled machine is the same machine, with
#                           its name and IPs (tailnet.nix puts it in place)
#   tailscale-auth-key      a reusable pre-auth key, valid 50 years, made on
#                           anthea: lets the machine log in (first boot, after
#                           a reinstall). A new one revokes the old one.
# Tags come from the host's services.tailnet.tags (tag:server for servers;
# none: user iztiev). Then commit and rebuild (or install) <host>: it joins
# as <host>.ts.iztiev.dev. A machine registered before it had a machine key
# in sops (it would come back as a new machine, <host>-1) is removed first,
# after asking.
#
# Needs `ssh anthea` (iztiev runs headscale there without sudo) and, for key,
# the admin age key. Other changes to anthea: ./hetzner/rebuild.sh anthea.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."
NIX=(nix --extra-experimental-features "nix-command flakes")
export SOPS_AGE_KEY_FILE=${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}
SERVER=anthea
USER_NAME=iztiev

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 1; }

command -v jq >/dev/null || die "jq not found"
hs() { ssh -n -o BatchMode=yes "$SERVER" headscale "$@"; }

check_host() {
  [ -n "${1:-}" ] || usage
  [ -f "hosts/$1/default.nix" ] || die "no hosts/$1"
  [ "$1" != "$SERVER" ] || die "$SERVER runs Headscale and isn't a member of the mesh"
}

# registered <host>: its registrations, as a JSON list
registered() {
  hs nodes list -o json | jq -c --arg h "$1" '[.[]? | select(.given_name == $h or .name == $h)]'
}

# remove_registered <host> <question>: list, ask, delete. Returns 1 if none.
remove_registered() {
  local nodes answer id
  nodes=$(registered "$1")
  [ "$(jq length <<<"$nodes")" -gt 0 ] || return 1
  jq -r '.[] | "  id \(.id): \(.given_name), \(.ip_addresses | join(" ")), online: \(.online // false)"' <<<"$nodes"
  read -rp "$2 [y/N] " answer
  [[ "${answer,,}" == y* ]] || die "cancelled"
  for id in $(jq -r '.[].id' <<<"$nodes"); do
    hs nodes delete --identifier "$id" --force >/dev/null
  done
  green "Removed $1 from the mesh."
}

key() {
  local host=$1 secrets tags user_id args old_prefix id machine_key
  secrets=secrets/hosts/$host.yaml
  command -v sops >/dev/null || die "sops not found"
  [ -f "$SOPS_AGE_KEY_FILE" ] || die "no admin age key at $SOPS_AGE_KEY_FILE"
  grep -q "path_regex: secrets/hosts/$host\\\\.yaml" .sops.yaml \
    || die "no creation rule for $secrets in .sops.yaml"

  tags=$("${NIX[@]}" eval --json ".#nixosConfigurations.$host.config.services.tailnet.tags" | jq -r 'join(",")')
  user_id=$(hs users list -o json | jq -r --arg u "$USER_NAME" '.[]? | select(.name == $u) | .id')
  [ -n "$user_id" ] || die "no user $USER_NAME on $SERVER"

  # New secrets file: encrypted from the start (empty), filled in below
  if [ ! -f "$secrets" ]; then
    echo '{}' | sops encrypt --filename-override "$secrets" --input-type json --output-type yaml /dev/stdin > "$secrets.tmp"
    mv "$secrets.tmp" "$secrets"
    git add -N "$secrets"
  fi

  # The machine key: made here, once (same format as Headscale's keys)
  if ! sops -d --extract '["tailscale-machine-key"]' "$secrets" >/dev/null 2>&1; then
    remove_registered "$host" "$host is registered with an identity that isn't in sops (above). Remove it, so the machine joins as $host again?" || true
    machine_key=$("${NIX[@]}" run nixpkgs#headscale -- generate private-key 2>/dev/null)
    [[ "$machine_key" == privkey:* ]] || die "could not make a machine key"
    jq -n --arg k "$machine_key" '$k' | sops set --value-stdin "$secrets" '["tailscale-machine-key"]'
    unset machine_key
    green "New machine key for $host."
  fi

  # The pre-auth key: a new one; the current one's prefix (hskey-auth-<id>-)
  # to revoke it afterwards (anthea lists keys by that prefix only)
  old_prefix=$(sops -d --extract '["tailscale-auth-key"]' "$secrets" 2>/dev/null | cut -c1-23 || true)
  args=(preauthkeys create --user "$user_id" --reusable --expiration 438000h -o json)
  [ -n "$tags" ] && args+=(--tags "$tags")
  hs "${args[@]}" | jq '.key' | sops set --value-stdin "$secrets" '["tailscale-auth-key"]'
  sops -d --extract '["tailscale-auth-key"]' "$secrets" | grep -q '^hskey-auth-' \
    || die "the pre-auth key didn't reach $secrets"
  if [[ "$old_prefix" == hskey-auth-* ]]; then
    for id in $(hs preauthkeys list -o json \
                  | jq -r --arg p "$old_prefix" '.[]? | select(.key | startswith($p)) | .id'); do
      hs preauthkeys expire --id "$id" >/dev/null
      echo "Revoked the previous pre-auth key (id $id)."
    done
  fi

  green "Keys for $host (${tags:-user $USER_NAME}) in $secrets."
  echo "Commit, then rebuild $host: it joins as $host.ts.iztiev.dev."
}

case "${1:-}" in
  nodes)
    hs nodes list
    ;;
  key)
    check_host "${2:-}"
    key "$2"
    ;;
  remove)
    check_host "${2:-}"
    remove_registered "$2" "Remove $2 from the mesh? It can't connect until it gets a new key." \
      || die "$2 isn't in the mesh"
    ;;
  *)
    usage
    ;;
esac
