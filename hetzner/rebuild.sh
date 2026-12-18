#!/usr/bin/env bash
# Rebuild one of this flake's Hetzner servers (hosts/<name>) from this repo on
# any workstation (x86 or ARM: the same everywhere).
#
#   ./hetzner/rebuild.sh <host>                  build and switch
#   ./hetzner/rebuild.sh <host> --dirty          the same with uncommitted changes (emergencies)
#   ./hetzner/rebuild.sh <host> [--dirty] <action> [nixos-rebuild options]
#                        action: switch (default), boot, test, dry-activate
#
# Evaluated here, built on the server itself (--build-host), so packages come
# from cache.nixos.org at the datacenter's speed. Activated there with sudo:
# the prompt "[sudo] password for <host>" wants iztiev's password (root can't
# log in over SSH).
#
# Only committed states: the build is stamped with the commit (flake.nix:
# system.configurationRevision), so the server always runs something that is
# in git (`ssh <host> nixos-version --configuration-revision`). Untracked
# files don't count: a flake ignores them.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 1; }

[ $# -ge 1 ] || usage
HOST=$1
shift
DIRTY=0
if [ "${1:-}" = --dirty ]; then
  DIRTY=1
  shift
fi
ACTION=switch
case "${1:-}" in
  switch|boot|test|dry-activate) ACTION=$1; shift ;;
esac

[ -f "hosts/$HOST/default.nix" ] || die "no hosts/$HOST"
# Hetzner servers are the minimal ones; workstations rebuild themselves
grep -q 'roles.minimal.enable = true' "hosts/$HOST/default.nix" \
  || die "$HOST is not a server (roles.minimal): rebuild it on itself"

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  if [ "$DIRTY" -eq 1 ]; then
    red "Deploying uncommitted changes: $HOST will report <commit>-dirty."
  else
    git status --short --untracked-files=no >&2
    die "uncommitted changes (above): commit them first, or use '$0 $HOST --dirty'"
  fi
fi
# Not fatal, but the commit should reach GitHub too
if upstream=$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null) \
   && [ -n "$(git log --oneline "$upstream..HEAD")" ]; then
  red "Note: commits not pushed to $upstream yet; push after deploying."
fi

nixos-rebuild "$ACTION" --flake ".#$HOST" --build-host "$HOST" --target-host "$HOST" \
  --sudo --ask-sudo-password "$@"
