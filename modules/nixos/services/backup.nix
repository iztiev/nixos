# Nightly restic backups to the Hetzner Storage Box (Falkenstein, away from
# the Helsinki servers).
#
# Each host has its own sub-account on the box, locked to its own directory,
# and logs in with its own SSH key, so a host can't read or delete another
# host's backups. The box takes daily snapshots of its own (kept 10 days),
# which a host can't touch: they cover a damaged or deleted repository.
#
# Secrets, in secrets/hosts/<host>.yaml:
#   backup-ssh-key    the host's SSH key for its sub-account; its public half
#                     is keys/backup/<host>.pub, which goes into the
#                     sub-account's .ssh/authorized_keys (docs/backups.md)
#   restic-password   encrypts the repository; without it the backups are
#                     unreadable, so it is also in the admin's sops access
#
# On the host, as root: restic-backup snapshots / restore / check ...
{ config, lib, pkgs, ... }:
let
  cfg = config.services.backup-custom;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  sshKey = config.sops.secrets.backup-ssh-key.path;

  sshCommand = "ssh ${cfg.user}@${cfg.host} -p 23 -i ${sshKey} -o IdentitiesOnly=yes -s sftp";
  repository = "sftp:${cfg.user}@${cfg.host}:restic";

  # restic with this host's repository, for other services (restores). Its
  # own cache directory: systemd services have no $HOME, where restic would
  # put it by default.
  restic = pkgs.writeShellScriptBin "restic-backup" ''
    export RESTIC_CACHE_DIR="''${RESTIC_CACHE_DIR:-/var/cache/restic-backup}"
    export RESTIC_REPOSITORY=${lib.escapeShellArg repository}
    export RESTIC_PASSWORD_FILE=${config.sops.secrets.restic-password.path}
    exec ${lib.getExe pkgs.restic} -o sftp.command=${lib.escapeShellArg sshCommand} "$@"
  '';
in
{
  options.services.backup-custom = {
    enable = lib.mkEnableOption "nightly restic backups to the Storage Box";

    user = lib.mkOption {
      type = lib.types.str;
      example = "u756726-sub1";
      description = "This host's Storage Box sub-account.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "u756726.your-storagebox.de";
      description = "The Storage Box.";
    };

    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "What to back up.";
    };

    prepareCommand = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Run (as root) before each backup, e.g. to dump a database into `paths`.";
    };

    restic = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = restic;
      description = "restic-backup: restic preset with this host's repository.";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets.backup-ssh-key.sopsFile = hostSecrets;
    sops.secrets.restic-password.sopsFile = hostSecrets;

    # The box's host key (ssh-keyscan -p 23 <box>). Its ED25519 fingerprint,
    # SHA256:XqONwb1S0zuj5A1CDxpOSuD2hnAArV1A3wKY7Z3sdgM, is the one Hetzner
    # publishes: https://docs.hetzner.com/storage/storage-box/general/
    programs.ssh.knownHosts.storagebox = {
      hostNames = [ "[${cfg.host}]:23" ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIICf9svRenC/PLKIL9nk6K/pxQgoiFC41wTNvoIncOxs";
    };

    services.restic.backups.storagebox = {
      inherit repository;
      inherit (cfg) paths;
      passwordFile = config.sops.secrets.restic-password.path;
      extraOptions = [ "sftp.command='${sshCommand}'" ];
      initialize = true;
      createWrapper = false;   # restic-backup below instead
      backupPrepareCommand = lib.mkIf (cfg.prepareCommand != "") cfg.prepareCommand;
      # 03:00 local time (± 30 min), or at boot if the machine was off
      timerConfig = {
        OnCalendar = "03:00";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 5"
        "--keep-monthly 12"
      ];
    };

    environment.systemPackages = [ restic ];
  };
}
