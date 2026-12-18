#!/usr/bin/env bash
# Unattended-as-possible install of one of this flake's machines (hosts/<name>).
# Asks which one. Runs from the NixOS minimal ISO, or from another Linux live
# system (e.g. Omarchy on thea) once Nix is installed there.
#
# Prerequisites: booted in UEFI mode (rhea: Secure Boot in Setup Mode) and
# connected to the network. Not on the NixOS ISO: install Nix first, then open
# a new root shell:
#   sh <(curl -L https://nixos.org/nix/install) --daemon
# Then, as root:
#
#   bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)
#
# What it does, in order (nothing is wiped until step 5):
#   1. clones this repo to /tmp/nixos and asks which machine to install
#   2. checks the disk used by its config against the hardware (asks for it if
#      the config still has a placeholder)
#   3. asks for the sops admin age key and verifies it can decrypt the secrets
#   4. decrypts the GitHub SSH key from the secrets, for private flake inputs
#      (thea's glymur-firmware); kept in /tmp only, deleted on exit
#   5. asks for confirmation, then runs disko (wipes the NixOS disk)
#   6. copies repo (remote switched to SSH) and network connections into /mnt,
#      and generates hardware-configuration.nix if the config has a placeholder
#   7. creates the SSH host key the new system decrypts its secrets with, puts
#      it in .sops.yaml and re-encrypts with the admin key. The admin key itself
#      is not copied to the new system.
#   8. nixos-install --flake .#<machine>
set -euo pipefail

REPO_URL="https://github.com/iztiev/nixos"
# Remote for the installed copy: push over SSH (keys exist only after first boot)
REPO_SSH_URL="git@github.com:iztiev/nixos.git"
SRC=/tmp/nixos
USER_NAME=iztiev
NIX=(nix --extra-experimental-features "nix-command flakes")
# GitHub's published SSH host key, pinned instead of trusting first contact
GITHUB_HOST_KEY="github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl"
# numtide's binary cache, as in modules/nixos/roles/common.nix: the live system
# doesn't have it configured, so pass it to nixos-install directly
CACHE_OPTS=(
  --option extra-substituters "https://cache.numtide.com"
  --option extra-trusted-public-keys "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
)

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$*"; }
die()   { red "ERROR: $*"; exit 1; }

# Temporary files with secrets in them; all removed on exit
TMP_PATHS=()
cleanup() { rm -rf "${TMP_PATHS[@]}"; }
trap cleanup EXIT

# nixos-install and nixos-generate-config: on the NixOS ISO they exist, on
# another live system run them from nixpkgs
nixos_tool() {
  if command -v "$1" >/dev/null; then
    "$@"
  else
    "${NIX[@]}" shell nixpkgs#nixos-install-tools -c "$@"
  fi
}

# ── 0. Sanity ────────────────────────────────────────────────────────────────
[ "$(id -u)" -eq 0 ] || die "run as root (sudo -i first)"
[ -d /sys/firmware/efi ] || die "not booted in UEFI mode"
command -v nix >/dev/null || die "Nix is not installed. Install it (see the top of this script), then open a new root shell"
curl -sfI https://cache.nixos.org >/dev/null || die "no network: connect first (e.g. 'nmtui')"

# ── 1. Repo, machine ─────────────────────────────────────────────────────────
step "Cloning $REPO_URL to $SRC"
if [ -d "$SRC/.git" ]; then
  echo "$SRC already exists, using it as-is"
else
  "${NIX[@]}" shell nixpkgs#git -c git clone "$REPO_URL" "$SRC"
fi

step "Machine"
mapfile -t HOSTS < <(find "$SRC/hosts" -mindepth 2 -maxdepth 2 -name default.nix -printf '%h\n' | xargs -n1 basename | sort)
[ "${#HOSTS[@]}" -gt 0 ] || die "no machines found under $SRC/hosts"
while :; do
  read -rp "Which machine to install? (${HOSTS[*]}): " HOST
  HOST="${HOST//[[:space:]]/}"
  HOST="${HOST,,}"
  known=0
  for h in "${HOSTS[@]}"; do [ "$h" = "$HOST" ] && known=1; done
  if [ "$known" -eq 0 ]; then
    red "Unknown machine '$HOST'. Choose one of: ${HOSTS[*]}"
    continue
  fi
  # A valid name can still be the wrong machine (rhea typed on thea): its
  # CPU type must match this hardware
  HOST_SYSTEM=$(sed -n 's|.*nixpkgs\.hostPlatform *= *"\([^"]*\)".*|\1|p' "$SRC/hosts/$HOST/default.nix" | head -1)
  [ -n "$HOST_SYSTEM" ] || die "hosts/$HOST/default.nix sets no nixpkgs.hostPlatform"
  if [ "$HOST_SYSTEM" != "$(uname -m)-linux" ]; then
    red "$HOST is $HOST_SYSTEM, but this machine is $(uname -m)-linux. Wrong machine?"
    continue
  fi
  read -rp "Install $HOST ($HOST_SYSTEM) on this computer? [y/N] " ok
  ok="${ok//[[:space:]]/}"
  case "${ok,,}" in y|yes) break ;; esac
done
green "Installing: $HOST"
HOST_DIR="$SRC/hosts/$HOST"
[ -f "$HOST_DIR/disko.nix" ] || die "hosts/$HOST has no disko.nix"

# Disks to never wipe, per machine. rhea: Windows lives on its own disk
# (Samsung SSD 980 1TB), booted from the firmware boot menu.
case "$HOST" in
  rhea) KEEP_DISK=/dev/disk/by-id/nvme-eui.002538db31a00ce3 ;;
  *)    KEEP_DISK="" ;;
esac

# ── 2. Disks ─────────────────────────────────────────────────────────────────
step "Checking disks"
NIXOS_DISK=$(sed -n 's|.*device = "\(/dev/disk/by-id/[^"]*\)".*|\1|p' "$HOST_DIR/disko.nix" | head -1)
[ -n "$NIXOS_DISK" ] || die "could not read the disk from hosts/$HOST/disko.nix"

if [[ "$NIXOS_DISK" == *PLACEHOLDER* ]]; then
  # Not filled in yet: pick it here and write it into disko.nix (commit it
  # after the first boot; the installed repo copy gets this change)
  echo "hosts/$HOST/disko.nix has no disk yet. Disks on this machine:"
  echo
  lsblk -dno NAME,SIZE,MODEL,TRAN | grep -v -E '^(loop|zram|sr)' || true
  echo
  ls -l /dev/disk/by-id/ | grep -v -E -- '-part[0-9]+ ' | grep -E 'nvme|ata|scsi|usb' || true
  echo
  while :; do
    read -rp "NixOS disk, as /dev/disk/by-id/<name> (whole disk, not a -partN): " d
    d="${d//[[:space:]]/}"
    [[ "$d" == /dev/disk/by-id/* ]] || d="/dev/disk/by-id/$d"
    if [[ "$d" == *-part[0-9]* ]]; then red "That is a partition; give the whole disk."; continue; fi
    if [ -e "$d" ]; then break; fi
    red "$d does not exist."
  done
  sed -i "s|$NIXOS_DISK|$d|" "$HOST_DIR/disko.nix"
  NIXOS_DISK="$d"
  green "hosts/$HOST/disko.nix now uses $NIXOS_DISK"
fi

[ -e "$NIXOS_DISK" ] || { ls -l /dev/disk/by-id/ | grep -v -- -part; die "NixOS disk $NIXOS_DISK not found. Fix hosts/$HOST/disko.nix"; }
NIXOS_DEV=$(readlink -f "$NIXOS_DISK")
if lsblk -nro MOUNTPOINT "$NIXOS_DEV" | grep -q .; then
  die "$NIXOS_DEV has mounted partitions (the live USB stick?). Refusing."
fi

if [ -n "$KEEP_DISK" ]; then
  [ -e "$KEEP_DISK" ] || { ls -l /dev/disk/by-id/ | grep -v -- -part; die "Disk to keep $KEEP_DISK not found. Fix KEEP_DISK in install.sh"; }
  KEEP_DEV=$(readlink -f "$KEEP_DISK")
  [ "$NIXOS_DEV" != "$KEEP_DEV" ] || die "NixOS disk and the disk to keep resolve to the same device ($NIXOS_DEV)"
  ESP_TYPE=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
  lsblk -nro PARTTYPE "$KEEP_DEV" | grep -qi "$ESP_TYPE" \
    || die "no EFI partition on $KEEP_DEV. Is that really the Windows disk?"
fi

echo
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL,PARTLABEL "$NIXOS_DEV" ${KEEP_DISK:+"$KEEP_DEV"}
echo
green "WIPE    : $NIXOS_DEV  ($(lsblk -dno MODEL,SIZE "$NIXOS_DEV" | xargs))"
[ -z "$KEEP_DISK" ] || green "KEEP    : $KEEP_DEV  ($(lsblk -dno MODEL,SIZE "$KEEP_DEV" | xargs))  (Windows)"

# ── 3. Age key ───────────────────────────────────────────────────────────────
step "sops admin age key"
KEY_TMP=$(mktemp /tmp/age-key.XXXXXX)
TMP_PATHS+=("$KEY_TMP")
chmod 600 "$KEY_TMP"
# Fetch sops up front, so a failed check below really means a wrong key
"${NIX[@]}" shell nixpkgs#sops -c sops --version >/dev/null || die "could not fetch sops"
while :; do
  read -rp "Type the admin age key (AGE-SECRET-KEY-1...), then Enter: " AGE_KEY
  # Typed by hand: drop spaces, accept lowercase (age keys are canonically uppercase)
  AGE_KEY=$(printf '%s' "$AGE_KEY" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')
  printf '%s\n' "$AGE_KEY" > "$KEY_TMP"
  if [[ "$AGE_KEY" == AGE-SECRET-KEY-1* ]] && \
     SOPS_AGE_KEY_FILE="$KEY_TMP" "${NIX[@]}" shell nixpkgs#sops -c \
       sops -d --extract '["iztiev-password"]' "$SRC/secrets/common.yaml" >/dev/null 2>&1; then
    green "Key OK: secrets/common.yaml decrypts"
    break
  fi
  red "That key cannot decrypt secrets/common.yaml. Try again (Ctrl-C to abort)."
done
unset AGE_KEY

# ── 4. GitHub key for private inputs ─────────────────────────────────────────
# Private flake inputs (thea's glymur-firmware) are fetched over SSH, and root
# on the live system has no GitHub key. Use the one from the secrets, for this
# run only: git (and so Nix's fetcher) picks it up from GIT_SSH_COMMAND.
step "GitHub SSH key for private flake inputs"
GH_TMP=$(mktemp -d /tmp/gh-key.XXXXXX)
TMP_PATHS+=("$GH_TMP")
chmod 700 "$GH_TMP"
SOPS_AGE_KEY_FILE="$KEY_TMP" "${NIX[@]}" shell nixpkgs#sops -c \
  sops -d --extract '["private_keys"]["id_github"]' "$SRC/secrets/workstation.yaml" > "$GH_TMP/id_github" \
  || die "could not decrypt private_keys/id_github from secrets/workstation.yaml"
chmod 600 "$GH_TMP/id_github"
printf '%s\n' "$GITHUB_HOST_KEY" > "$GH_TMP/known_hosts"
# -F /dev/null: ignore any ssh config, so only this key is offered
export GIT_SSH_COMMAND="ssh -F /dev/null -i $GH_TMP/id_github -o IdentitiesOnly=yes -o UserKnownHostsFile=$GH_TMP/known_hosts -o StrictHostKeyChecking=yes -o BatchMode=yes"
"${NIX[@]}" shell nixpkgs#git -c git ls-remote git@github.com:iztiev/nixos.git HEAD >/dev/null \
  || die "the GitHub key from the secrets cannot reach GitHub"
green "GitHub key OK (used for this install only)"

# ── 5. Partition ─────────────────────────────────────────────────────────────
step "Partition + format with disko"
red "ALL DATA ON $NIXOS_DEV WILL BE DESTROYED."
read -rp "Type WIPE to continue: " answer
[ "$answer" = "WIPE" ] || die "aborted"

"${NIX[@]}" run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --yes-wipe-all-disks --flake "$SRC#$HOST"
mountpoint -q /mnt && mountpoint -q /mnt/boot || die "disko did not mount /mnt and /mnt/boot"

# ── 6. Copy repo, network, hardware config ───────────────────────────────────
step "Copying repo and network connections into /mnt"
DST="/mnt/home/$USER_NAME/nixos"
mkdir -p "/mnt/home/$USER_NAME"
cp -a "$SRC" "$DST"
"${NIX[@]}" shell nixpkgs#git -c \
  git -C "$DST" remote set-url origin "$REPO_SSH_URL"

if compgen -G "/etc/NetworkManager/system-connections/*.nmconnection" >/dev/null; then
  mkdir -p /mnt/etc/NetworkManager/system-connections
  cp /etc/NetworkManager/system-connections/*.nmconnection /mnt/etc/NetworkManager/system-connections/
  chmod 600 /mnt/etc/NetworkManager/system-connections/*
  echo "WiFi/network connections copied"
else
  echo "No NetworkManager connections found. Run 'nmtui' after first boot."
fi

HW="$DST/hosts/$HOST/hardware-configuration.nix"
if grep -q PLACEHOLDER "$HW"; then
  step "Generating hosts/$HOST/hardware-configuration.nix"
  # Filesystems come from disko.nix, so leave them out
  HW_NEW=$(nixos_tool nixos-generate-config --root /mnt --no-filesystems --show-hardware-config) \
    || die "nixos-generate-config failed"
  [ -n "$HW_NEW" ] || die "nixos-generate-config printed nothing"
  printf '%s\n' "$HW_NEW" > "$HW"
  green "Written (commit it after the first boot)"
fi

# ── 7. Host key for sops ─────────────────────────────────────────────────────
# The new system decrypts its secrets with its own SSH host key (sops-nix,
# modules/nixos/services/sops.nix). Create it now, so they work from the first boot,
# and make it a recipient: rewrite this host's line in .sops.yaml, then
# re-encrypt every file with the admin key.
step "SSH host key for sops"
mkdir -p /mnt/etc/ssh
rm -f /mnt/etc/ssh/ssh_host_ed25519_key /mnt/etc/ssh/ssh_host_ed25519_key.pub
"${NIX[@]}" shell nixpkgs#openssh -c \
  ssh-keygen -q -t ed25519 -N "" -C "root@$HOST" -f /mnt/etc/ssh/ssh_host_ed25519_key
RECIPIENT=$("${NIX[@]}" run nixpkgs#ssh-to-age < /mnt/etc/ssh/ssh_host_ed25519_key.pub)
[[ "$RECIPIENT" == age1* ]] || die "could not derive the age recipient of the host key"
grep -q "^  - &$HOST age1" "$DST/.sops.yaml" || die "no '&$HOST' key line in .sops.yaml"
sed -i "s|^\(  - &$HOST \)age1[a-z0-9]*|\1$RECIPIENT|" "$DST/.sops.yaml"
for f in "$DST"/secrets/*.yaml "$DST"/secrets/hosts/*.yaml; do
  [ -e "$f" ] || continue
  (cd "$DST" && SOPS_AGE_KEY_FILE="$KEY_TMP" "${NIX[@]}" shell nixpkgs#sops -c \
     sops updatekeys -y "${f#"$DST"/}") || die "sops updatekeys failed for $f"
done
# Check with the host key alone, the way sops-nix will decrypt at boot: as an
# age key converted from it. Empty HOME, so no other key can be picked up.
HOSTKEY_TMP=$(mktemp -d /tmp/hostkey.XXXXXX)
TMP_PATHS+=("$HOSTKEY_TMP")
"${NIX[@]}" run nixpkgs#ssh-to-age -- -private-key \
  -i /mnt/etc/ssh/ssh_host_ed25519_key -o "$HOSTKEY_TMP/age.txt"
CHECK_FILES=(secrets/common.yaml)
[ -e "$DST/secrets/hosts/$HOST.yaml" ] && CHECK_FILES+=("secrets/hosts/$HOST.yaml")
for f in "${CHECK_FILES[@]}"; do
  (cd "$DST" && env HOME="$HOSTKEY_TMP" XDG_CONFIG_HOME="$HOSTKEY_TMP" \
     SOPS_AGE_KEY_FILE="$HOSTKEY_TMP/age.txt" \
     "${NIX[@]}" shell nixpkgs#sops -c sops -d "$f" >/dev/null) \
    || die "the new host key cannot decrypt $f"
done
green "Host key OK: $RECIPIENT (decrypts ${CHECK_FILES[*]})"

# ── 8. Install ───────────────────────────────────────────────────────────────
step "nixos-install (this takes a while)"
nixos_tool nixos-install --flake "$DST#$HOST" --no-root-passwd "${CACHE_OPTS[@]}"

step "Done"
echo "Installed $HOST. Next:"
echo "  1. reboot and remove the USB stick"
if grep -q 'boot.secure-boot.enable = true' "$DST/hosts/$HOST/default.nix"; then
  echo "  2. first boot creates Secure Boot keys and reboots by itself; the second boot enrolls them"
  echo "     (log in as $USER_NAME, then check: sbctl status)"
fi
echo "  3. log in as $USER_NAME; in ~/nixos, commit and push what the install changed:"
(cd "$DST" && "${NIX[@]}" shell nixpkgs#git -c git status --short) | sed 's/^/       /'
read -rp "Reboot now? [y/N] " r
r="${r//[[:space:]]/}"
case "${r,,}" in
  y|yes)
    sync
    umount -R /mnt 2>/dev/null || true
    reboot
    ;;
  *)
    echo "Not rebooting. Run 'reboot' when ready."
    ;;
esac
