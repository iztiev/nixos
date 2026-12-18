#!/usr/bin/env bash
# Install one of this flake's Hetzner servers (hosts/<name>) from scratch, from
# this repo on any workstation (x86 or ARM: the same everywhere).
#
#   ./deploy-hetzner.sh <host> [extra nixos-anywhere options]
#   ./deploy-hetzner.sh --kexec-only <host>
#
# The server must first run a Hetzner system that lets root in with
# ~/.ssh/id_hetzner: Rescue, or a Rebuild with Ubuntu, in the Hetzner Console
# with that key selected. (Installed NixOS allows no root login.)
#
# Its address is the HostName of `Host <host>` in the SSH config
# (modules/home-manager/ssh/files/config). The script connects to
# root@<that IP>, not root@<host>: the Host block pins the NixOS host key
# (HostKeyAlias) and the login keys (IdentitiesOnly), which don't fit the
# rescue system. Old host keys of <host> and its IP are removed from
# ~/.ssh/known_hosts. id_hetzner's passphrase is asked once (an ssh-agent of
# this run's own, stopped on exit).
#
# nixos-anywhere kexecs the server into a NixOS installer in RAM, partitions
# it with hosts/<host>/disko.nix and builds the system there, on the server
# (packages download from cache.nixos.org at the datacenter's speed).
#
# --kexec-only: only boot the server into the NixOS installer and show what
# it sees (disks, network), then stop. Nothing is written to its disk, and no
# keys or secrets here change; a reboot returns it to its old system.
#
# Otherwise, in order (the disk is wiped only in step 3):
#   1. creates the SSH host key the new system decrypts its secrets with, puts
#      it in .sops.yaml (and keys/hosts/<host>.pub) and re-encrypts the secrets
#      with the admin key (~/.config/sops/age/keys.txt)
#   2. generates hosts/<host>/hardware-configuration.nix on the server if it
#      is still a placeholder
#   3. nixos-anywhere: kexec, disko (WIPES the disk in disko.nix), install,
#      with the host key copied in, then reboot
# Afterwards: commit and push what it changed (it prints the list), and
# rebuild the workstations so they trust the new host key.
#
# The host's own extra binary caches are passed to the build. Nix only accepts
# them from a trusted user (root, in the installer); otherwise it builds those
# parts.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
NIX=(nix --extra-experimental-features "nix-command flakes")
ANYWHERE=("${NIX[@]}" run github:nix-community/nixos-anywhere --)
KEY=$HOME/.ssh/id_hetzner

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$*"; }
die()   { red "ERROR: $*"; exit 1; }

KEXEC_ONLY=0
if [ "${1:-}" = --kexec-only ]; then KEXEC_ONLY=1; shift; fi
[ $# -ge 1 ] || die "usage: $0 [--kexec-only] <host> [nixos-anywhere options]"
HOST=$1
shift

[ -f "hosts/$HOST/default.nix" ] || die "no hosts/$HOST"
[ -f "hosts/$HOST/disko.nix" ] || die "hosts/$HOST has no disko.nix"
[ -f "$KEY" ] || die "no $KEY"

# The server's address, from the SSH config
ADDR=$(ssh -G "$HOST" 2>/dev/null | awk '$1 == "hostname" { print $2 }')
[ -n "$ADDR" ] && [ "$ADDR" != "$HOST" ] \
  || die "no 'HostName' for Host $HOST in the SSH config (modules/home-manager/ssh/files/config); rebuild after adding it"
TARGET=root@$ADDR

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# id_hetzner with a passphrase: unlock it once in this run's own ssh-agent,
# and don't hand it to nixos-anywhere: with -i it runs ssh-keygen on its copy
# of the key, which asks for the passphrase and can't use an agent. Without
# -i it makes a temporary key of its own (no passphrase) and puts it on the
# server with ssh-copy-id, which logs in through the agent.
SSH_OPTS=(-i "$KEY" -o IdentitiesOnly=yes)
ANYWHERE_KEY=(-i "$KEY")
if ! ssh-keygen -y -P "" -f "$KEY" >/dev/null 2>&1; then
  eval "$(ssh-agent -s)" >/dev/null
  trap 'rm -rf "$TMP"; ssh-agent -k >/dev/null 2>&1' EXIT
  ssh-add "$KEY" || die "could not unlock $KEY"
  ANYWHERE_KEY=()
fi

# Whatever the server runs now (rescue, Ubuntu, the installer) has a host key
# that changes with every reinstall: don't check or record it
NO_HOSTKEY=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR)

step "Checking root@$ADDR ($HOST) with $KEY"
ssh "${SSH_OPTS[@]}" "${NO_HOSTKEY[@]}" -o ConnectTimeout=15 "$TARGET" true \
  || die "can't log in as root@$ADDR with $KEY: is it in Rescue (or a fresh Ubuntu) with that key?"

# ── Kexec test ───────────────────────────────────────────────────────────────
if [ "$KEXEC_ONLY" -eq 1 ]; then
  step "Booting $HOST ($ADDR) into the NixOS installer (kexec only, disk untouched)"
  # --flake is required, but nothing is built in the kexec phase
  "${ANYWHERE[@]}" --phases kexec --flake ".#$HOST" --target-host "$TARGET" "${ANYWHERE_KEY[@]}" "$@"
  step "What the installer sees"
  ssh "${SSH_OPTS[@]}" "${NO_HOSTKEY[@]}" "$TARGET" '
    uname -r
    lsblk -o NAME,SIZE,MODEL,FSTYPE,PARTLABEL
    ip -br addr
    ip route
    free -h | head -2'
  green "The installer runs in RAM. 'ssh ${SSH_OPTS[*]} root@$ADDR reboot' returns to the old system."
  exit 0
fi

# ── 1. Host key and secrets ──────────────────────────────────────────────────
step "SSH host key for sops"
ADMIN_KEY=${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}
[ -f "$ADMIN_KEY" ] || die "no admin age key at $ADMIN_KEY"
grep -q "^  - &$HOST age1" .sops.yaml || die "no '&$HOST' key line in .sops.yaml"

DISK=$(sed -n 's|.*device = "\([^"]*\)".*|\1|p' "hosts/$HOST/disko.nix" | head -1)
red "This WIPES $DISK on $HOST ($ADDR) and installs NixOS."
read -rp "Type WIPE to continue: " answer
[ "$answer" = WIPE ] || die "aborted"

# The old host keys are gone with the old system
ssh-keygen -R "$HOST" >/dev/null 2>&1 || true
ssh-keygen -R "$ADDR" >/dev/null 2>&1 || true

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
# --build-on remote: evaluated here, built on the server (see the top)
ARGS=(--flake ".#$HOST" --target-host "$TARGET" --extra-files "$TMP/extra" --build-on remote)
HW="hosts/$HOST/hardware-configuration.nix"
if grep -q PLACEHOLDER "$HW"; then
  # Generated on the server in the installer, filesystems left out (disko)
  ARGS+=(--generate-hardware-config nixos-generate-config "$HW")
fi

# The host's extra binary caches, for the build on the server
SUBST=$("${NIX[@]}" eval --raw ".#nixosConfigurations.$HOST.config.nix.settings" \
  --apply 's: builtins.concatStringsSep " " (s.extra-substituters or [ ])')
KEYS=$("${NIX[@]}" eval --raw ".#nixosConfigurations.$HOST.config.nix.settings" \
  --apply 's: builtins.concatStringsSep " " (s.extra-trusted-public-keys or [ ])')
ARGS+=(--option extra-substituters "$SUBST" --option extra-trusted-public-keys "$KEYS")

step "nixos-anywhere: $HOST on $ADDR"
"${ANYWHERE[@]}" "${ARGS[@]}" "${ANYWHERE_KEY[@]}" "$@"

step "Done"
echo "Installed $HOST. It reboots into NixOS."
echo "1. Commit and push what the install changed:"
git status --short | sed 's/^/     /'
echo "2. Rebuild this workstation (and the others), so they trust the new host key."
echo "3. Then: ssh $HOST"
