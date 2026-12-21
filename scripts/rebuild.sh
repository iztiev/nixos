#!/usr/bin/env bash
# Rebuild any machine of this flake (hosts/<name>) from this repo, without
# logging into it: the Hetzner servers, and also gaia, thea or rhea (x86 or
# ARM, from either).
#
#   ./scripts/rebuild.sh <host>                  build and switch
#   ./scripts/rebuild.sh <host> <specialisation> build and switch into it (thea: llm)
#   ./scripts/rebuild.sh <host> --dirty          the same with uncommitted changes (emergencies)
#   ./scripts/rebuild.sh <host> [--dirty] [<action>] [<specialisation>] [nixos-rebuild options]
#                        action: switch (default), boot, test, dry-activate
#
# As `rebuild` on the machine itself: without a specialisation, switch goes
# to the default system, also when the machine runs a specialisation now
# (thea in its llm entry: ./scripts/rebuild.sh thea llm keeps it there).
#
# Evaluated here, built on the machine itself (--build-host), so it downloads
# from the binary caches itself and its CPU type doesn't matter here (thea is
# ARM). Activated there with sudo: the prompt "[sudo] password for <host>"
# wants iztiev's password (root can't log in over SSH). The machine you're on
# is simply rebuilt here.
#
# Machines with a copy of this repo (~/nixos: all but the minimal servers)
# then get it moved to the deployed commit (git pull), so a `rebuild` there
# later doesn't go back to an older state. Only when that commit is pushed.
#
# Only committed states: the build is stamped with the commit (flake.nix:
# system.configurationRevision), so the machine always runs something that is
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

# A specialisation by name: --specialisation <name> for nixos-rebuild
if [ $# -gt 0 ] && [[ "$1" != -* ]]; then
  SPECS=$(nix eval --json ".#nixosConfigurations.$HOST.config.specialisation" \
    --apply builtins.attrNames 2>/dev/null | tr -d '[]"' | tr ',' ' ')
  case " $SPECS " in
    *" $1 "*) ;;
    *) die "$HOST has no specialisation '$1' (has: ${SPECS:-none})" ;;
  esac
  case "$ACTION" in
    switch|test) ;;
    *) die "a specialisation goes with switch or test (boot always makes the default system the boot default)" ;;
  esac
  set -- --specialisation "$1" "${@:2}"
fi

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  if [ "$DIRTY" -eq 1 ]; then
    red "Deploying uncommitted changes: $HOST will report <commit>-dirty."
  else
    git status --short --untracked-files=no >&2
    die "uncommitted changes (above): commit them first, or use '$0 $HOST --dirty'"
  fi
fi
# Not fatal, but the commit should reach GitHub too
PUSHED=1
if upstream=$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null) \
   && [ -n "$(git log --oneline "$upstream..HEAD")" ]; then
  PUSHED=0
  red "Note: commits not pushed to $upstream yet; push after deploying."
fi

if [ "$HOST" = "$(hostname)" ]; then
  # This machine: an ordinary local rebuild
  nixos-rebuild "$ACTION" --flake ".#$HOST" --sudo "$@"
  exit
fi

nixos-rebuild "$ACTION" --flake ".#$HOST" --build-host "$HOST" --target-host "$HOST" \
  --sudo --ask-sudo-password "$@"

# Its copy of the repo, if it has one, to the deployed commit
case "$ACTION" in switch|boot) ;; *) exit 0 ;; esac
grep -q 'roles.minimal.enable = true' "hosts/$HOST/default.nix" && exit 0
COMMIT=$(git rev-parse HEAD)
if [ "$DIRTY" -eq 1 ] || [ "$PUSHED" -eq 0 ]; then
  red "Note: $HOST's ~/nixos is not updated (deployed state not on GitHub): git pull there once pushed."
  exit 0
fi
# ff-only: a checkout with its own commits or changes stays as it is
# shellcheck disable=SC2029  # $COMMIT is expanded here on purpose
if ssh "$HOST" "cd ~/nixos && git pull -q --ff-only && [ \"\$(git rev-parse HEAD)\" = $COMMIT ]"; then
  echo "$HOST's ~/nixos is at ${COMMIT:0:7} too."
else
  red "Note: could not move $HOST's ~/nixos to ${COMMIT:0:7} (own commits or changes there?): check it."
fi
