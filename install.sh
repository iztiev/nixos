#!/usr/bin/env bash
# Unattended-as-possible install of host "rhea" from the NixOS minimal ISO.
#
# Prerequisites: booted the ISO in UEFI mode (Secure Boot in Setup Mode) and
# connected to the network (`nmtui`). Then, as root:
#
#   bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)
#
# What it does, in order (nothing is wiped until step 4):
#   1. clones this repo to /tmp/nixos
#   2. checks the disk names used by the config against the hardware
#   3. asks for the sops age key and verifies it can decrypt secrets.yaml
#   4. asks for confirmation, then runs disko (wipes the NixOS disk)
#   5. copies repo (remote switched to SSH), age key and WiFi connections into /mnt
#   6. nixos-install --flake .#rhea
set -euo pipefail

REPO_URL="https://github.com/iztiev/nixos"
# Remote for the installed copy: push over SSH (keys exist only after first boot)
REPO_SSH_URL="git@github.com:iztiev/nixos.git"
SRC=/tmp/nixos
HOST=rhea
USER_NAME=iztiev
NIX=(nix --extra-experimental-features "nix-command flakes")

red()   { printf '\e[1;31m%s\e[0m\n' "$*"; }
green() { printf '\e[1;32m%s\e[0m\n' "$*"; }
step()  { printf '\n\e[1;34m==> %s\e[0m\n' "$*"; }
die()   { red "ERROR: $*"; exit 1; }

# ── 0. Sanity ────────────────────────────────────────────────────────────────
[ "$(id -u)" -eq 0 ] || die "run as root (sudo -i first)"
[ -d /sys/firmware/efi ] || die "not booted in UEFI mode"
curl -sfI https://cache.nixos.org >/dev/null || die "no network: connect with 'nmtui' first"

# ── 1. Repo ──────────────────────────────────────────────────────────────────
step "Cloning $REPO_URL to $SRC"
if [ -d "$SRC/.git" ]; then
  echo "$SRC already exists, using it as-is"
else
  "${NIX[@]}" shell nixpkgs#git -c git clone "$REPO_URL" "$SRC"
fi

# ── 2. Disks ─────────────────────────────────────────────────────────────────
step "Checking disks"
NIXOS_DISK=$(sed -n 's|.*device = "\(/dev/disk/by-id/[^"]*\)".*|\1|p' "$SRC/hosts/rhea/disko.nix" | head -1)
# Windows disk. No module references it any more (Windows is booted from the
# firmware boot menu, not systemd-boot), but it is kept here so the checks below
# can refuse to wipe it. Samsung SSD 980 1TB.
WIN_DISK=/dev/disk/by-id/nvme-eui.002538db31a00ce3
[ -n "$NIXOS_DISK" ] || die "could not read disk from hosts/rhea/disko.nix"

[ -e "$NIXOS_DISK" ] || { ls -l /dev/disk/by-id/ | grep -v -- -part; die "NixOS disk $NIXOS_DISK not found. Fix hosts/rhea/disko.nix"; }
[ -e "$WIN_DISK" ]   || { ls -l /dev/disk/by-id/ | grep -v -- -part; die "Windows disk $WIN_DISK not found. Fix WIN_DISK in install.sh"; }

NIXOS_DEV=$(readlink -f "$NIXOS_DISK")
WIN_DEV=$(readlink -f "$WIN_DISK")
[ "$NIXOS_DEV" != "$WIN_DEV" ] || die "NixOS and Windows disk resolve to the same device ($NIXOS_DEV)"

ESP_TYPE=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
lsblk -nro PARTTYPE "$WIN_DEV" | grep -qi "$ESP_TYPE" \
  || die "no EFI partition on Windows disk $WIN_DEV. Is that really the Windows disk?"
if lsblk -nro MOUNTPOINT "$NIXOS_DEV" | grep -q .; then
  die "$NIXOS_DEV has mounted partitions (the USB stick?). Refusing."
fi

echo
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL,PARTLABEL "$NIXOS_DEV" "$WIN_DEV"
echo
green "WIPE    : $NIXOS_DEV  ($(lsblk -dno MODEL,SIZE "$NIXOS_DEV" | xargs))"
green "KEEP    : $WIN_DEV  ($(lsblk -dno MODEL,SIZE "$WIN_DEV" | xargs))  (Windows)"

# ── 3. Age key ───────────────────────────────────────────────────────────────
step "sops age key"
KEY_TMP=$(mktemp /tmp/age-key.XXXXXX)
chmod 600 "$KEY_TMP"
trap 'rm -f "$KEY_TMP"' EXIT
# Fetch sops up front, so a failed check below really means a wrong key
"${NIX[@]}" shell nixpkgs#sops -c sops --version >/dev/null || die "could not fetch sops"
while :; do
  read -rp "Type the age key (AGE-SECRET-KEY-1...), then Enter: " AGE_KEY
  # Typed by hand: drop spaces, accept lowercase (age keys are canonically uppercase)
  AGE_KEY=$(printf '%s' "$AGE_KEY" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')
  printf '%s\n' "$AGE_KEY" > "$KEY_TMP"
  if [[ "$AGE_KEY" == AGE-SECRET-KEY-1* ]] && \
     SOPS_AGE_KEY_FILE="$KEY_TMP" "${NIX[@]}" shell nixpkgs#sops -c \
       sops -d --extract '["iztiev-password"]' "$SRC/secrets.yaml" >/dev/null 2>&1; then
    green "Key OK: secrets.yaml decrypts"
    break
  fi
  red "That key cannot decrypt secrets.yaml. Try again (Ctrl-C to abort)."
done
unset AGE_KEY

# ── 4. Partition ─────────────────────────────────────────────────────────────
step "Partition + format with disko"
red "ALL DATA ON $NIXOS_DEV WILL BE DESTROYED."
read -rp "Type WIPE to continue: " answer
[ "$answer" = "WIPE" ] || die "aborted"

"${NIX[@]}" run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --yes-wipe-all-disks --flake "$SRC#$HOST"
mountpoint -q /mnt && mountpoint -q /mnt/boot || die "disko did not mount /mnt and /mnt/boot"

# ── 5. Copy repo, key, WiFi ──────────────────────────────────────────────────
step "Copying repo, age key and network connections into /mnt"
mkdir -p "/mnt/home/$USER_NAME" /mnt/var/lib/sops-nix
cp -a "$SRC" "/mnt/home/$USER_NAME/nixos"
"${NIX[@]}" shell nixpkgs#git -c \
  git -C "/mnt/home/$USER_NAME/nixos" remote set-url origin "$REPO_SSH_URL"
install -m 600 "$KEY_TMP" /mnt/var/lib/sops-nix/key.txt

if compgen -G "/etc/NetworkManager/system-connections/*.nmconnection" >/dev/null; then
  mkdir -p /mnt/etc/NetworkManager/system-connections
  cp /etc/NetworkManager/system-connections/*.nmconnection /mnt/etc/NetworkManager/system-connections/
  chmod 600 /mnt/etc/NetworkManager/system-connections/*
  echo "WiFi/network connections copied"
else
  echo "No NetworkManager connections found. Run 'nmtui' after first boot."
fi

# ── 6. Install ───────────────────────────────────────────────────────────────
step "nixos-install (this takes a while)"
nixos-install --flake "/mnt/home/$USER_NAME/nixos#$HOST" --no-root-passwd

step "Done"
cat <<EOF
Installed. Next:
  1. reboot and remove the USB stick
  2. first boot creates Secure Boot keys and reboots by itself; the second boot enrolls them
  3. log in as $USER_NAME, then check: sbctl status
  4. commit the updated flake.lock in ~/nixos (disko was added to it during install)
EOF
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
