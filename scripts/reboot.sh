#!/usr/bin/env bash
# Reboot any machine of this flake from here, into its default system or one
# of its specialisations (extra boot entries, e.g. thea's "llm").
#
#   ./scripts/reboot.sh <host>              into whatever runs there now
#   ./scripts/reboot.sh <host> main         into the default system
#   ./scripts/reboot.sh <host> <name>       into specialisation <name> (thea: llm)
#   add --no-wait to return at once instead of waiting for it to come back
#
# It runs the machine's own `reboot` command (modules/home-manager/update):
# the newest generation's entry, booted once (the boot menu default stays as
# it is). The servers (xraya, anthea, freya) have no Home Manager and no
# specialisations: they just reboot. Asks for iztiev's sudo password there.
# Then waits until the machine answers over SSH again and shows what it runs.
# The machine you're on simply reboots.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")/.."

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
die()   { red "ERROR: $*" >&2; exit 1; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 1; }

WAIT=1
ARGS=()
for a in "$@"; do
  case "$a" in
    --no-wait) WAIT=0 ;;
    -h|--help) usage ;;
    *) ARGS+=("$a") ;;
  esac
done
[ ${#ARGS[@]} -ge 1 ] && [ ${#ARGS[@]} -le 2 ] || usage
HOST=${ARGS[0]}
ENTRY=${ARGS[1]:-}

[ -f "hosts/$HOST/default.nix" ] || die "no hosts/$HOST"
[[ "$ENTRY" =~ ^[A-Za-z0-9_-]*$ ]] || die "not an entry name: $ENTRY"

if [ "$HOST" = "$(hostname)" ]; then
  # This machine: its own reboot command (no waiting, obviously)
  exec reboot ${ENTRY:+"$ENTRY"}
fi

running() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$HOST" 'basename "$(readlink -f /run/current-system)"' 2>/dev/null; }
before=$(running) || die "$HOST doesn't answer over SSH"
echo "$HOST runs: $before"

# On the machine: its reboot command if it has one (it checks the entry name
# before asking for sudo), otherwise a plain reboot. -t for the sudo prompt.
rc=0
ssh -t "$HOST" "
  if [ -x /etc/profiles/per-user/\$USER/bin/reboot ]; then
    exec /etc/profiles/per-user/\$USER/bin/reboot $ENTRY
  elif [ -n '$ENTRY' ] && [ '$ENTRY' != main ]; then
    echo 'reboot: $HOST has no boot entry \"$ENTRY\" (only main)' >&2; exit 1
  else
    echo 'reboot: plain reboot'; exec sudo systemctl reboot
  fi" || rc=$?
# 255: the connection dropped, which a reboot does; anything else is an error
# reported there (wrong entry, wrong password)
[ "$rc" -eq 0 ] || [ "$rc" -eq 255 ] || exit "$rc"

[ "$WAIT" -eq 1 ] || exit 0
printf 'Waiting for %s to go down' "$HOST"
for _ in $(seq 60); do
  running >/dev/null || break
  printf .; sleep 2
done
printf '\nWaiting for %s to come back' "$HOST"
for _ in $(seq 120); do
  sleep 5
  if after=$(running); then
    printf '\n%s runs: %s\n' "$HOST" "$after"
    exit 0
  fi
  printf .
done
echo
die "$HOST isn't back after 10 minutes"
