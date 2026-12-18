#!/usr/bin/env bash
# Install one of this flake's machines (hosts/<name>) on a remote computer over
# SSH, from this repo on a workstation: servers (gaia, Hetzner) that already run
# some Linux reachable as root. nixos-anywhere kexecs the target into a NixOS
# installer in RAM, partitions it with hosts/<name>/disko.nix, and builds the
# system there, on the target (so this works the same from any workstation,
# x86 or ARM, and packages download from cache.nixos.org at the target's speed). For a machine you sit at, install.sh does the same
# from a live USB.
#
#   ./deploy-new.sh <host> root@<address> [extra nixos-anywhere options]
#   ./deploy-new.sh --kexec-only <host> root@<address>
#
# --kexec-only: only boot the target into the NixOS installer and check what
# it sees (disks, network), then stop. Nothing is written to its disk, and no
# keys or secrets here change; a reboot returns it to its old system.
#
# Otherwise, in order (the target's disk is wiped only in step 3):
#   1. creates the SSH host key the new system decrypts its secrets with, puts
#      it in .sops.yaml (and keys/hosts/<host>.pub) and re-encrypts the secrets
#      with the admin key (~/.config/sops/age/keys.txt)
#   2. generates hosts/<host>/hardware-configuration.nix on the target if it
#      is still a placeholder
#   3. nixos-anywhere: kexec, disko (WIPES the disk in disko.nix), install,
#      with the host key copied in, then reboot
# Commit and push what it changed afterwards (it prints the list).
#
# The host's own extra binary caches (e.g. gaia's t2linux kernel cache) are
# passed to the build here. Nix only accepts them from a trusted user
# (roles/common.nix makes wheel trusted); otherwise it builds those parts.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
NIX=(nix --extra-experimental-features "nix-command flakes")
ANYWHERE=("${NIX[@]}" run github:nix-community/nixos-anywhere --)

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$*"; }
die()   { red "ERROR: $*"; exit 1; }

KEXEC_ONLY=0
if [ "${1:-}" = --kexec-only ]; then KEXEC_ONLY=1; shift; fi
[ $# -ge 2 ] || die "usage: $0 [--kexec-only] <host> root@<address> [nixos-anywhere options]"
HOST=$1 TARGET=$2
shift 2

[ -f "hosts/$HOST/default.nix" ] || die "no hosts/$HOST"
[ -f "hosts/$HOST/disko.nix" ] || die "hosts/$HOST has no disko.nix"
[[ "$TARGET" == root@* ]] || die "the target must be root@<address> (nixos-anywhere needs root)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# An SSH key given to nixos-anywhere (-i <key>) is used for our own checks too
SSH_ID=()
args=("$@")
for i in "${!args[@]}"; do
  [ "${args[$i]}" = -i ] && SSH_ID=(-i "${args[$((i + 1))]}")
done

# If that key has a passphrase, unlock it once in an ssh-agent of this run's
# own (stopped on exit), and don't hand it to nixos-anywhere: with -i it runs
# ssh-keygen on its copy of the key, which asks for the passphrase and can't
# use an agent. Without -i it makes a temporary key of its own (no passphrase)
# and puts it on the target with ssh-copy-id, which logs in through the agent.
# Our own ssh calls below find the unlocked key in the agent too.
ANYWHERE_ARGS=("$@")
if [ ${#SSH_ID[@]} -gt 0 ] && ! ssh-keygen -y -P "" -f "${SSH_ID[1]}" >/dev/null 2>&1; then
  eval "$(ssh-agent -s)" >/dev/null
  trap 'rm -rf "$TMP"; ssh-agent -k >/dev/null 2>&1' EXIT
  ssh-add "${SSH_ID[1]}" || die "could not unlock ${SSH_ID[1]}"
  ANYWHERE_ARGS=()
  skip=0
  for a in "$@"; do
    if [ "$skip" -eq 1 ]; then skip=0; continue; fi
    if [ "$a" = -i ]; then skip=1; continue; fi
    ANYWHERE_ARGS+=("$a")
  done
fi

# ── Kexec test ───────────────────────────────────────────────────────────────
if [ "$KEXEC_ONLY" -eq 1 ]; then
  step "Booting $TARGET into the NixOS installer (kexec only, disk untouched)"
  # --flake is required, but nothing is built in the kexec phase
  "${ANYWHERE[@]}" --phases kexec --flake ".#$HOST" --target-host "$TARGET" "${ANYWHERE_ARGS[@]}"
  step "What the installer sees"
  # The installer has a new host key of its own: don't record it
  ssh "${SSH_ID[@]}" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$TARGET" '
    uname -r
    lsblk -o NAME,SIZE,MODEL,FSTYPE,PARTLABEL
    ip -br addr
    ip route
    free -h | head -2'
  green "The installer runs in RAM. 'ssh $TARGET reboot' returns to the old system."
  exit 0
fi

# ── 1. Host key and secrets ──────────────────────────────────────────────────
step "SSH host key for sops"
ADMIN_KEY=${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}
[ -f "$ADMIN_KEY" ] || die "no admin age key at $ADMIN_KEY"
grep -q "^  - &$HOST age1" .sops.yaml || die "no '&$HOST' key line in .sops.yaml"

DISK=$(sed -n 's|.*device = "\([^"]*\)".*|\1|p' "hosts/$HOST/disko.nix" | head -1)
red "This WIPES $DISK on $TARGET and installs $HOST."
read -rp "Type WIPE to continue: " answer
[ "$answer" = WIPE ] || die "aborted"

mkdir -p "$TMP/extra/etc/ssh"
ssh-keygen -q -t ed25519 -N "" -C "root@$HOST" -f "$TMP/extra/etc/ssh/ssh_host_ed25519_key"
RECIPIENT=$("${NIX[@]}" run nixpkgs#ssh-to-age < "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub")
[[ "$RECIPIENT" == age1* ]] || die "could not derive the age recipient of the host key"
sed -i "s|^\(  - &$HOST \)age1[a-z0-9]*|\1$RECIPIENT|" .sops.yaml
for f in secrets/*.yaml secrets/hosts/*.yaml; do
  [ -e "$f" ] || continue
  SOPS_AGE_KEY_FILE="$ADMIN_KEY" "${NIX[@]}" shell nixpkgs#sops -c sops updatekeys -y "$f" \
    || die "sops updatekeys failed for $f"
done
# Check with the host key alone, the way sops-nix will decrypt at boot
"${NIX[@]}" run nixpkgs#ssh-to-age -- -private-key \
  -i "$TMP/extra/etc/ssh/ssh_host_ed25519_key" -o "$TMP/age.txt"
CHECK_FILES=(secrets/common.yaml)
[ -e "secrets/hosts/$HOST.yaml" ] && CHECK_FILES+=("secrets/hosts/$HOST.yaml")
for f in "${CHECK_FILES[@]}"; do
  env HOME="$TMP" XDG_CONFIG_HOME="$TMP" SOPS_AGE_KEY_FILE="$TMP/age.txt" \
    "${NIX[@]}" shell nixpkgs#sops -c sops -d "$f" >/dev/null \
    || die "the new host key cannot decrypt $f"
done
# Its public half, so every machine trusts it by name (roles/common.nix)
sed 's/ *$//' "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub" > "keys/hosts/$HOST.pub"
git add -N "keys/hosts/$HOST.pub"
green "Host key OK: $RECIPIENT (decrypts ${CHECK_FILES[*]})"

# ── 2.-3. Install ────────────────────────────────────────────────────────────
# --build-on remote: evaluated here, built on the target (see the top)
ARGS=(--flake ".#$HOST" --target-host "$TARGET" --extra-files "$TMP/extra" --build-on remote)
HW="hosts/$HOST/hardware-configuration.nix"
if grep -q PLACEHOLDER "$HW"; then
  # Generated on the target in the installer, filesystems left out (disko)
  ARGS+=(--generate-hardware-config nixos-generate-config "$HW")
fi

# The host's extra binary caches, for the build on the target
SUBST=$("${NIX[@]}" eval --raw ".#nixosConfigurations.$HOST.config.nix.settings" \
  --apply 's: builtins.concatStringsSep " " (s.extra-substituters or [ ])')
KEYS=$("${NIX[@]}" eval --raw ".#nixosConfigurations.$HOST.config.nix.settings" \
  --apply 's: builtins.concatStringsSep " " (s.extra-trusted-public-keys or [ ])')
ARGS+=(--option extra-substituters "$SUBST" --option extra-trusted-public-keys "$KEYS")

step "nixos-anywhere: $HOST on $TARGET"
"${ANYWHERE[@]}" "${ARGS[@]}" "${ANYWHERE_ARGS[@]}"

step "Done"
echo "Installed $HOST. It reboots into NixOS; log in with: ssh $HOST"
echo "Commit and push what the install changed:"
git status --short | sed 's/^/  /'
