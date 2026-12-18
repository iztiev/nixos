# Headscale: the control server of the fleet's mesh VPN (a self-hosted
# Tailscale control plane; the machines run the stock Tailscale client).
#
# On its own public IP, nothing in front of it:
#   TCP 443   Headscale (control plane) and its embedded DERP relay, the
#             fallback path over HTTPS when two machines can't connect directly
#   TCP 80    Let's Encrypt HTTP-01 for the certificate of `domain`
#   UDP 3478  STUN: machines learn their public address, for direct connections
# The only relay is this one (derp.urls = [ ]): no Tailscale-run servers.
#
# Secrets, in secrets/hosts/<host>.yaml (generate with
# `headscale generate private-key`):
#   headscale-noise-private-key   the server's identity; changing it makes every
#                                 machine register again
#   headscale-derp-private-key    the relay's identity
# Everything else is state in /var/lib/headscale (db.sqlite: users, machines,
# their IPs, pre-auth keys), which can't be rebuilt from this repo. With
# `backup = true` (services.backup-custom, backup.nix) it is backed up nightly,
# and restored before Headscale's first start on a fresh install
# (headscale-restore.service), so a reinstall keeps every machine registered.
#
# The machine running Headscale doesn't join its own tailnet: it is managed
# over public SSH, so a broken mesh can't lock out the machine that fixes it.
#
# Users (`users` below) are created by headscale-users.service: Headscale keeps
# them only in its database, with no config setting for them. It creates the
# missing ones at every boot and deploy, and never deletes any (remove one
# with `sudo headscale users destroy --name <name>`).
#
# Admin, on the server: sudo headscale users list / nodes list /
# preauthkeys create --user <id> ...
{ config, lib, pkgs, ... }:
let
  cfg = config.services.headscale-server;
  stateDir = "/var/lib/headscale";
  dumpDir = "/var/backup/headscale";
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  secret = name: {
    sopsFile = hostSecrets;
    owner = config.services.headscale.user;
    restartUnits = [ "headscale.service" ];
  };
in
{
  options.services.headscale-server = {
    enable = lib.mkEnableOption "Headscale with its embedded DERP relay, on 443 with its own certificate";

    domain = lib.mkOption {
      type = lib.types.str;
      example = "hs.example.com";
      description = "Public hostname of the server (its DNS A/AAAA records point here).";
    };

    baseDomain = lib.mkOption {
      type = lib.types.str;
      default = "tailnet.internal";
      description = "MagicDNS suffix: machines are <name>.<baseDomain>. Must not contain `domain`.";
    };

    users = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[a-z0-9][a-z0-9-]*");
      default = [ ];
      example = [ "iztiev" ];
      description = "Users to create if missing (never deleted from here).";
    };

    backup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Back up the database (needs services.backup-custom) and restore it on a fresh install.";
    };

    policy = lib.mkOption {
      type = lib.types.attrs;
      description = "Access policy (Headscale's policy file, as Nix; written out as JSON).";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets.headscale-noise-private-key = secret "headscale-noise-private-key";
    sops.secrets.headscale-derp-private-key = secret "headscale-derp-private-key";

    services.headscale = {
      enable = true;
      # [::] accepts IPv4 too (dual-stack socket)
      address = "[::]";
      port = 443;
      settings = {
        server_url = "https://${cfg.domain}";

        tls_letsencrypt_hostname = cfg.domain;
        tls_letsencrypt_challenge_type = "HTTP-01";
        tls_letsencrypt_listen = ":80";

        noise.private_key_path = config.sops.secrets.headscale-noise-private-key.path;

        derp = {
          server = {
            enabled = true;
            region_id = 999;
            region_code = config.networking.hostName;
            region_name = "${config.networking.hostName} (Hetzner)";
            # Only this tailnet's machines may relay through it
            verify_clients = true;
            stun_listen_addr = "0.0.0.0:3478";
            private_key_path = config.sops.secrets.headscale-derp-private-key.path;
            automatically_add_embedded_derp_region = true;
          };
          urls = [ ];
          paths = [ ];
          auto_update_enabled = false;
        };

        dns = {
          magic_dns = true;
          base_domain = cfg.baseDomain;
          # Machines keep their own DNS (home routers resolve LAN names);
          # Tailscale only adds the base_domain names
          override_local_dns = false;
        };

        policy = {
          mode = "file";
          path = pkgs.writeText "headscale-policy.json" (builtins.toJSON cfg.policy);
        };

        # The CLI's socket: the headscale group may use it too (Headscale's own
        # default is owner-only), so admins in that group need no sudo
        unix_socket_permission = "0770";

        # Versions are pinned by flake.lock; upgrades are deliberate
        # (0.30 migrates the database irreversibly: back it up first)
        disable_check_updates = true;
        logtail.enabled = false;
      };
    };

    environment.systemPackages = [ config.services.headscale.package ];

    # Create the missing users, through Headscale's socket once it answers.
    # Re-run on deploy when the list changes (the script changes).
    systemd.services.headscale-users = lib.mkIf (cfg.users != [ ]) {
      description = "Create Headscale users";
      after = [ "headscale.service" ];
      requires = [ "headscale.service" ];
      wantedBy = [ "multi-user.target" ];
      path = [ config.services.headscale.package pkgs.jq ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "3min";
        User = config.services.headscale.user;
        Group = config.services.headscale.group;
      };
      script = ''
        # headscale.service is Type=simple: wait until its socket answers
        # (about 1 min; a call to a server that isn't up takes ~5 s to fail)
        existing=
        for _ in $(seq 10); do
          if existing=$(headscale users list -o json 2>/dev/null); then break; fi
          existing=
          sleep 1
        done
        [ -n "''${existing:-}" ] || { echo "Headscale doesn't answer" >&2; exit 1; }
        for user in ${lib.escapeShellArgs cfg.users}; do
          # An empty list is `null`
          if jq -e --arg u "$user" 'any(.[]?; .name == $u)' <<<"$existing" >/dev/null; then
            echo "user $user exists"
          else
            headscale users create "$user"
          fi
        done
      '';
    };

    # ── Backup and restore ──
    # Nightly: a consistent copy of the live database (sqlite .backup, safe
    # while Headscale writes), which restic then uploads.
    services.backup-custom = lib.mkIf cfg.backup {
      paths = [ dumpDir ];
      prepareCommand = ''
        install -d -m 0700 ${dumpDir}
        ${lib.getExe pkgs.sqlite} ${stateDir}/db.sqlite ".backup '${dumpDir}/db.sqlite'"
      '';
    };

    # Fresh install (no database yet): put the latest backup in place before
    # Headscale starts and would create an empty one. No repository or no
    # snapshot yet (the very first install) means starting empty; any other
    # failure (network, password) stops here, and Headscale doesn't start,
    # rather than start empty and get that backed up over the real one.
    # To start empty on purpose: sudo -u headscale touch ${stateDir}/db.sqlite
    systemd.services.headscale-restore = lib.mkIf cfg.backup {
      description = "Restore the Headscale database from the backup (fresh install only)";
      before = [ "headscale.service" ];
      requiredBy = [ "headscale.service" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.ConditionPathExists = "!${stateDir}/db.sqlite";
      path = [ config.services.backup-custom.restic pkgs.jq pkgs.coreutils ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "5min";
      };
      script = ''
        # The network may still be coming up: retry for about 2 minutes
        for _ in $(seq 12); do
          rc=0
          snapshots=$(restic-backup snapshots --json --path ${dumpDir}) || rc=$?
          case $rc in
            0) break ;;
            10) echo "No backup repository yet: starting with an empty database"; exit 0 ;;
          esac
          sleep 10
        done
        [ "$rc" -eq 0 ] || { echo "Backup repository not readable (restic exit $rc)" >&2; exit 1; }
        if [ "$(jq 'length' <<<"$snapshots")" -eq 0 ]; then
          echo "No backup of ${dumpDir} yet: starting with an empty database"
          exit 0
        fi

        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        restic-backup restore latest --path ${dumpDir} --target "$tmp"
        install -d -m 0750 -o ${config.services.headscale.user} -g ${config.services.headscale.group} ${stateDir}
        install -m 0640 -o ${config.services.headscale.user} -g ${config.services.headscale.group} \
          "$tmp${dumpDir}/db.sqlite" ${stateDir}/db.sqlite
        echo "Restored ${stateDir}/db.sqlite from snapshot $(jq -r 'max_by(.time).short_id' <<<"$snapshots")"
      '';
    };

    networking.firewall = {
      allowedTCPPorts = [ 80 443 ];
      allowedUDPPorts = [ 3478 ];
    };
  };
}
