#!/usr/bin/env bash
# Store a machine's current SSH host key in secrets/hostkeys/<host>.yaml
# (sops, admin key only), so its next reinstall puts the same key back:
# install.sh (workstations) and deploy-hetzner.sh (servers) reuse it. Then the
# secrets stay encrypted for it and the other machines keep trusting it.
#
#   ./save-host-key.sh            this machine (sudo asks for your password)
#   ./save-host-key.sh <host>     another one, over SSH (asks for iztiev's sudo
#                                 password there)
#
# Needed once per machine installed before reinstalls kept host keys; a new
# install stores its key by itself. The key is checked against
# keys/hosts/<host>.pub, the one the repo already trusts. Commit and push the
# file afterwards: reinstalls clone the repo from GitHub.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }

HOST=${1:-$(hostname)}
FILE=secrets/hostkeys/$HOST.yaml
PUB=keys/hosts/$HOST.pub

[ -d "hosts/$HOST" ] || die "no hosts/$HOST"
[ -f "$PUB" ] || die "no $PUB to check the key against"
command -v sops >/dev/null || die "sops not found"
export SOPS_AGE_KEY_FILE=${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}
[ -f "$SOPS_AGE_KEY_FILE" ] || die "no admin age key at $SOPS_AGE_KEY_FILE"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
KEY=$TMP/key

# Read the private key (root-only on the machine)
if [ "$HOST" = "$(hostname)" ]; then
  # The redirect is meant to run as you, into the private temp folder
  # shellcheck disable=SC2024
  ( umask 077; sudo cat /etc/ssh/ssh_host_ed25519_key > "$KEY" ) \
    || die "could not read /etc/ssh/ssh_host_ed25519_key"
else
  read -rsp "iztiev's sudo password on $HOST: " pw; echo
  ( umask 077
    printf '%s\n' "$pw" | ssh "$HOST" 'sudo -S -p "" cat /etc/ssh/ssh_host_ed25519_key' > "$KEY"
  ) || die "could not read /etc/ssh/ssh_host_ed25519_key on $HOST"
  unset pw
fi

# Only the key this repo already trusts for $HOST
[ "$(ssh-keygen -y -f "$KEY" | cut -d' ' -f1-2)" = "$(cut -d' ' -f1-2 "$PUB")" ] \
  || die "$HOST's host key doesn't match $PUB; not saved"

mkdir -p secrets/hostkeys
{ echo "ssh_host_ed25519_key: |"; sed 's/^/  /' "$KEY"; } \
  | sops encrypt --filename-override "$FILE" --input-type yaml --output-type yaml /dev/stdin \
    > "$TMP/out.yaml" \
  || die "could not encrypt the key into $FILE"
mv "$TMP/out.yaml" "$FILE"
git add -N "$FILE"
green "Saved $HOST's host key in $FILE. Commit and push it."
