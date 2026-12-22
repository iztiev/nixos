#!/usr/bin/env bash
# Clean up the Nix store of any machine of this flake from here, as the
# `cleanup` alias does on rhea and thea (home-manager/home.nix):
#
#   ./scripts/cleanup.sh <host>     e.g. gaia, xraya, hestia; or this machine
#
#   1. system generations: all but the newest two are deleted (the running
#      one stays, and one to roll back to)
#   2. iztiev's own profile: the same, where there is one (not on servers)
#   3. nix-collect-garbage -d: what nothing uses any more goes
#   4. nix store optimise: identical files hard-linked; prints what it freed
#
# Asks for iztiev's sudo password there (once). The weekly automatic cleanup
# (nix.gc, roles/common.nix) keeps 30 days; this keeps only two generations.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 1; }

[ $# -eq 1 ] || usage
case "$1" in -h|--help) usage ;; esac
HOST=$1
[ -f "hosts/$HOST/default.nix" ] || die "no hosts/$HOST"

# Runs on the machine, as iztiev
read -r -d '' SCRIPT <<'EOF' || true
set -euo pipefail
size() { df -B1 --output=used /nix/store | tail -1; }
sudo -v
start=$(size)
echo "System generations: keeping the newest two"
sudo nix-env --delete-generations +2 --profile /nix/var/nix/profiles/system
if [ -e "$HOME/.local/state/nix/profiles/profile" ] || [ -e /nix/var/nix/profiles/per-user/"$USER"/profile ]; then
  echo "iztiev's profile: keeping the newest two"
  nix-env --delete-generations +2
fi
echo "Collecting garbage"
sudo nix-collect-garbage -d | tail -1
before=$(size)
echo "Optimising the store"
sudo nix store optimise
after=$(size)
echo "Optimise freed: $(numfmt --to=iec-i --suffix=B -- $((before - after)))"
echo "In all, the disk has $(numfmt --to=iec-i --suffix=B -- $((start - $(size)))) more free"
EOF

if [ "$HOST" = "$(hostname)" ]; then
  exec bash -c "$SCRIPT"
fi
# -t for the sudo prompt
exec ssh -t "$HOST" "bash -c $(printf '%q' "$SCRIPT")"
