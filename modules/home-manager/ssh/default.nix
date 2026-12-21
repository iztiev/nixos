{ config, lib, osConfig, ... }:
let
  host = osConfig.networking.hostName;
  hasHostKey = osConfig.sops.secrets ? "id_${host}";
in
{
  # ── SSH ──
  # Directly manage SSH config file to ensure it's always created
  home.file.".ssh/config" = {
    source = ./files/config;
    force = true;
  };

  # ── This machine's own key ──
  # id_<host>: private half from sops (modules/nixos/services/sops.nix), public
  # half from keys/users/<host>.pub. Used for the other machines (files/config).
  home.file.".ssh/id_${host}" = lib.mkIf hasHostKey {
    source = config.lib.file.mkOutOfStoreSymlink osConfig.sops.secrets."id_${host}".path;
    force = true;
  };
  home.file.".ssh/id_${host}.pub" = lib.mkIf hasHostKey {
    source = ../../../keys/users + "/${host}.pub";
  };

  # ── GitHub key, on every host (modules/nixos/services/sops.nix) ──
  home.file.".ssh/id_github" = {
    source = config.lib.file.mkOutOfStoreSymlink osConfig.sops.secrets."private_keys/id_github".path;
    force = true;
  };

  # ── Disable SSH Agent ──
  # Prevents gcr-ssh-agent from starting and caching SSH keys
  # You will be prompted for your passphrase on every SSH use
  systemd.user.services.gcr-ssh-agent = {
    Unit.RefuseManualStart = true;
  };
  systemd.user.sockets.gcr-ssh-agent = {
    Unit.RefuseManualStart = true;
  };

  # ── SSH Directory ──
  # Create ~/.ssh with mode 700 before Home Manager links files into it
  # (it would otherwise create it with 755). Also tightens an existing one.
  home.activation.sshDir = config.lib.dag.entryBefore ["writeBoundary"] ''
    $DRY_RUN_CMD install -d -m 700 "$HOME/.ssh"
    $DRY_RUN_CMD chmod 700 "$HOME/.ssh"
  '';

  # ── SSH Public Keys with Secret Emails ──
  # Build id_dilcher.pub using the email-work secret
  home.activation.sshDilcherPubKey = config.lib.dag.entryAfter ["writeBoundary"] ''
    if [ -f /run/secrets/email-work ]; then
      EMAIL_WORK=$(cat /run/secrets/email-work)
      SSH_PUB_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFzWSM7wSnAL65rJXZaDgcMo9ZmPKM1ZfhZaS9QF5GVD $EMAIL_WORK"

      mkdir -p "$HOME/.ssh"
      echo "$SSH_PUB_KEY" > "$HOME/.ssh/id_dilcher.pub"
      $DRY_RUN_CMD chmod 644 "$HOME/.ssh/id_dilcher.pub"
      echo "Created id_dilcher.pub with email from sops secret"
    else
      echo "Warning: /run/secrets/email-work not found, skipping id_dilcher.pub creation"
    fi
  '';

  # Build id_github.pub using the git-email secret (every host)
  home.activation.sshGithubPubKey = config.lib.dag.entryAfter ["writeBoundary"] ''
    if [ -r ${osConfig.sops.secrets.git-email.path} ]; then
      EMAIL_GMAIL=$(cat ${osConfig.sops.secrets.git-email.path})
      SSH_PUB_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPFPV4++2NsKJGEs8q9U0CTQ0S1jYLW6nGU/0Xx5F8mC $EMAIL_GMAIL"

      mkdir -p "$HOME/.ssh"
      echo "$SSH_PUB_KEY" > "$HOME/.ssh/id_github.pub"
      $DRY_RUN_CMD chmod 644 "$HOME/.ssh/id_github.pub"
      echo "Created id_github.pub with email from sops secret"
    else
      echo "Warning: git-email secret not found, skipping id_github.pub creation"
    fi
  '';

  # Build id_iztiev.pub using the email-proton secret
  home.activation.sshIztievPubKey = config.lib.dag.entryAfter ["writeBoundary"] ''
    if [ -f /run/secrets/email-proton ]; then
      EMAIL_PROTON=$(cat /run/secrets/email-proton)
      SSH_PUB_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEQc892IeAUy+SlNx5dFPy8f7VVuwumx+EG+3HicUzc9 $EMAIL_PROTON"

      mkdir -p "$HOME/.ssh"
      echo "$SSH_PUB_KEY" > "$HOME/.ssh/id_iztiev.pub"
      $DRY_RUN_CMD chmod 644 "$HOME/.ssh/id_iztiev.pub"
      echo "Created id_iztiev.pub with email from sops secret"
    else
      echo "Warning: /run/secrets/email-proton not found, skipping id_iztiev.pub creation"
    fi
  '';

  # Build id_hetzner.pub using the email-proton secret
  home.activation.sshHetznerPubKey = config.lib.dag.entryAfter ["writeBoundary"] ''
    if [ -f /run/secrets/email-proton ]; then
      EMAIL_PROTON=$(cat /run/secrets/email-proton)
      SSH_PUB_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL8c0Yv+V3h3wV5dH7dYp3Rp6IC6FwpUOEaU213jPxJ7 $EMAIL_PROTON"

      mkdir -p "$HOME/.ssh"
      echo "$SSH_PUB_KEY" > "$HOME/.ssh/id_hetzner.pub"
      $DRY_RUN_CMD chmod 644 "$HOME/.ssh/id_hetzner.pub"
      echo "Created id_hetzner.pub with email from sops secret"
    else
      echo "Warning: /run/secrets/email-proton not found, skipping id_hetzner.pub creation"
    fi
  '';

  # Build id_megahost.pub using the email-megahost secret
  home.activation.sshMegahostPubKey = config.lib.dag.entryAfter ["writeBoundary"] ''
    if [ -f /run/secrets/email-megahost ]; then
      EMAIL_MEGAHOST=$(cat /run/secrets/email-megahost)
      SSH_PUB_KEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOzFFQxALi+W2+uSEM1wzgu6pjOuEEdM6884KA7M1c5F $EMAIL_MEGAHOST"

      mkdir -p "$HOME/.ssh"
      echo "$SSH_PUB_KEY" > "$HOME/.ssh/id_megahost.pub"
      $DRY_RUN_CMD chmod 644 "$HOME/.ssh/id_megahost.pub"
      echo "Created id_megahost.pub with email from sops secret"
    else
      echo "Warning: /run/secrets/email-megahost not found, skipping id_megahost.pub creation"
    fi
  '';
}
