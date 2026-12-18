#!/usr/bin/env bash
# Manage the clients of the xray VLESS/REALITY server on xraya
# (modules/nixos/services/xray-server.nix), from this repo on a workstation.
#
#   ./xraya.sh list                   client names
#   ./xraya.sh add <name>             new client: commit, deploy, push, share link
#   ./xraya.sh remove <name>          revoke a client: commit, deploy, push
#   ./xraya.sh link <name> [--qr]     share link (vless://...), or a QR code
#   ./xraya.sh deploy                 rebuild xraya to apply the changes
#   ./xraya.sh deploy --dirty         the same with uncommitted changes (emergencies)
#
# A client's name is lowercase letters, digits and '-' (e.g. pixel, mom-phone).
# Its UUID and shortId go into secrets/hosts/xraya.yaml (sops, admin key),
# the name into hosts/xraya/xray-clients.nix. add and remove commit just these
# two files, deploy (one sudo password prompt) and push, so they need a clean
# working tree to start from.
#
# deploy refuses uncommitted changes, so xraya only ever runs a commit
# (`nixos-version --configuration-revision` there shows which one).
#
# For a NixOS workstation as client (services.xray-custom, xray.nix), put the
# printed values into secrets/hosts/<host>.yaml: vless-id, vless-short-id,
# vless-public-key, vless-email.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
SERVER=xraya
SECRETS=secrets/hosts/$SERVER.yaml
LIST=hosts/$SERVER/xray-clients.nix
NIX=(nix --extra-experimental-features "nix-command flakes")

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }

command -v sops >/dev/null || die "sops not found"
export SOPS_AGE_KEY_FILE=${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}
[ -f "$SOPS_AGE_KEY_FILE" ] || die "no admin age key at $SOPS_AGE_KEY_FILE"

names()  { sed -n 's/^ *"\([a-z0-9-]*\)" *$/\1/p' "$LIST"; }
exists() { names | grep -qx "$1"; }
get()    { sops -d --extract "[\"$1\"]" "$SECRETS"; }
check_name() {
  [[ "${1:-}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "invalid name '${1:-}': use a-z, 0-9 and '-'"
}

# Uncommitted changes would end up in (or block) the commit and deploy of
# add/remove: refuse before changing anything
require_clean() {
  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    git status --short --untracked-files=no >&2
    die "uncommitted changes (above): commit or stash them first"
  fi
}

deploy() {
  # Evaluated here, built on xraya itself (--build-host), so this works the
  # same from any workstation, x86 or ARM, and packages come from
  # cache.nixos.org at the datacenter's speed. Activated there with sudo
  # (iztiev's password: root can't log in over SSH).
  nixos-rebuild switch --flake ".#$SERVER" --build-host "$SERVER" --target-host "$SERVER" \
    --sudo --ask-sudo-password
}

# commit_deploy_push <message>: commit the two client files, deploy, push
commit_deploy_push() {
  git add "$SECRETS" "$LIST"
  git commit -q -m "$1" -- "$SECRETS" "$LIST"
  green "Committed: $1"
  if ! deploy; then
    red "The deploy failed; the commit is made but not pushed."
    die "fix it, then: $0 deploy && git push"
  fi
  git push -q || die "deployed, but the push failed: push it yourself (git push)"
  green "Deployed and pushed."
}

link() {
  local name=$1 domain
  domain=$(get domain)
  printf 'vless://%s@%s:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=%s&fp=chrome&pbk=%s&sid=%s&type=tcp#%s\n' \
    "$(get "xray-client-$name-id")" "$domain" "$domain" "$(get xray-reality-public-key)" \
    "$(get "xray-client-$name-short-id")" "$name"
}

case "${1:-}" in
  list)
    names
    ;;

  add)
    name=${2:-}; check_name "$name"
    exists "$name" && die "$name already exists"
    require_clean
    uuid=$(cat /proc/sys/kernel/random/uuid)
    # shortIds must be unique: REALITY matches them before the UUID
    taken=$(for n in $(names); do get "xray-client-$n-short-id"; echo; done)
    while sid=$(openssl rand -hex 8); grep -qx "$sid" <<<"$taken"; do :; done
    sops set "$SECRETS" "[\"xray-client-$name-id\"]" "\"$uuid\""
    sops set "$SECRETS" "[\"xray-client-$name-short-id\"]" "\"$sid\""
    # Insert before the list's closing bracket
    sed -i "s/^\]$/  \"$name\"\n]/" "$LIST"
    exists "$name" || die "could not add $name to $LIST"
    commit_deploy_push "xraya: add client $name"
    echo "Share link for $name (v2rayN, v2rayNG, Streisand, ...):"
    link "$name"
    echo "Or as QR code: $0 link $name --qr"
    ;;

  remove)
    name=${2:-}; check_name "$name"
    exists "$name" || die "no client $name"
    [ "$(names | wc -l)" -gt 1 ] || die "$name is the last client; add another first"
    require_clean
    read -rp "Revoke $name? [y/N] " answer
    [[ "${answer,,}" == y* ]] || die "cancelled"
    sops unset "$SECRETS" "[\"xray-client-$name-id\"]"
    sops unset "$SECRETS" "[\"xray-client-$name-short-id\"]"
    sed -i "/^ *\"$name\" *$/d" "$LIST"
    commit_deploy_push "xraya: remove client $name"
    ;;

  link)
    name=${2:-}; check_name "$name"
    exists "$name" || die "no client $name"
    if [ "${3:-}" = --qr ]; then
      link "$name" | "${NIX[@]}" run nixpkgs#qrencode -- -t ansiutf8 -m 2
      echo "The QR code is a credential: clear the screen afterwards (clear)."
    else
      link "$name"
    fi
    ;;

  deploy)
    # Only committed states: the build is stamped with the commit
    # (flake.nix: system.configurationRevision), so xraya always runs
    # something that is in git. Untracked files don't count: a flake ignores them.
    if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
      if [ "${2:-}" = --dirty ]; then
        red "Deploying uncommitted changes: xraya will report <commit>-dirty."
      else
        git status --short --untracked-files=no >&2
        die "uncommitted changes (above): commit them first, or use '$0 deploy --dirty'"
      fi
    fi
    # Not fatal, but the commit should reach GitHub too
    if upstream=$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null) \
       && [ -n "$(git log --oneline "$upstream..HEAD")" ]; then
      red "Note: commits not pushed to $upstream yet; push after deploying."
    fi
    deploy
    ;;

  *)
    sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'
    exit 1
    ;;
esac
