# Seafile (file sync, the `domain` site), on freya. The public side is
# xraya's Caddy (web-front.nix), which forwards the site over the Hetzner
# private network to port 8000 here; that port is open only on the private
# interface. The site is also xray's cover site on xraya (xray-server.nix).
#
#   internet ──> xraya :443 xray ──> Caddy ──> 10.0.0.x:8000 (here) ──> seafile
#
# Seafile Pro 13 (free without a license for up to three users), MariaDB and
# Redis run as Podman containers (Seafile isn't packaged in nixpkgs). They
# share the `seafile` network; only Seafile is published, on loopback.
#   /var/lib/seafile/mysql    MariaDB
#   /var/lib/seafile/data     Seafile's config and logs (/shared in the container)
#   S3 buckets (s3 below)     the files themselves: commit, fs and block objects
# Full-text search is off: no Elasticsearch (2 GB of RAM for one user); file
# names are still searchable.
#
# Secrets, in secrets/hosts/<host>.yaml: domain, acme-email,
# seafile-jwt-private-key, seafile-db-password, seafile-db-root-password,
# seafile-admin-email and seafile-admin-password (the last two are used only
# when Seafile starts on an empty data folder), seafile-s3-key-id and
# seafile-s3-secret (the S3 access key and secret key).
{ config, lib, pkgs, ... }:
let
  cfg = config.services.seafile-server;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  ph = config.sops.placeholder;
  podman = "${config.virtualisation.podman.package}/bin/podman";
  units = map (n: "podman-${n}.service") [ "seafile-db" "seafile-redis" "seafile" ];

  # Seafile's own config file, written on its first start
  seafeventsConf = "/var/lib/seafile/data/seafile/conf/seafevents.conf";
  # Indexing off in seafevents.conf. Exit 0: it was on and is now off;
  # exit 1: nothing changed (already off, or no file yet).
  searchOff = pkgs.writeShellScript "seafile-search-off" ''
    conf=${seafeventsConf}
    [ -f "$conf" ] || exit 1
    [ "$(${pkgs.crudini}/bin/crudini --get "$conf" "INDEX FILES" enabled 2>/dev/null)" = false ] && exit 1
    ${pkgs.crudini}/bin/crudini --set "$conf" "INDEX FILES" enabled false
  '';
in
{
  options.services.seafile-server = {
    enable = lib.mkEnableOption "Seafile in Podman, served to xraya's Caddy (web-front.nix)";

    listenAddress = lib.mkOption {
      type = lib.types.str;
      example = "10.0.0.5";
      description = "Address Seafile is published on (port 8000): this server's private IP.";
    };

    privateInterface = lib.mkOption {
      type = lib.types.str;
      default = "enp7s0";
      description = "The private network's interface, the only one port 8000 is open on.";
    };

    backup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Back up the databases, the config and seahub-data nightly (needs
        services.backup-custom). The files themselves are in S3, not in this backup.
      '';
    };

    # Object storage for the files. Changing it doesn't move existing files.
    s3 = {
      host = lib.mkOption {
        type = lib.types.str;
        example = "hel1.your-objectstorage.com";
        description = "S3 endpoint (no https://).";
      };
      region = lib.mkOption { type = lib.types.str; example = "hel1"; };
      buckets = {
        commit = lib.mkOption { type = lib.types.str; description = "Bucket for commit objects."; };
        fs = lib.mkOption { type = lib.types.str; description = "Bucket for fs objects."; };
        block = lib.mkOption { type = lib.types.str; description = "Bucket for file blocks."; };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets = lib.genAttrs [
      "domain"
      "seafile-jwt-private-key"
      "seafile-db-password"
      "seafile-db-root-password"
      "seafile-admin-email"
      "seafile-admin-password"
      "seafile-s3-key-id"
      "seafile-s3-secret"
    ] (_: { sopsFile = hostSecrets; });

    # Env files, read by podman (--env-file) and systemd: KEY=value, no quotes
    # (podman would keep them as part of the value).
    sops.templates = {
      "seafile-db.env" = {
        content = ''
          MYSQL_ROOT_PASSWORD=${ph.seafile-db-root-password}
        '';
        restartUnits = [ "podman-seafile-db.service" ];
      };
      "seafile.env" = {
        content = ''
          SEAFILE_SERVER_HOSTNAME=${ph.domain}
          SEAFILE_MYSQL_DB_PASSWORD=${ph.seafile-db-password}
          INIT_SEAFILE_MYSQL_ROOT_PASSWORD=${ph.seafile-db-root-password}
          JWT_PRIVATE_KEY=${ph.seafile-jwt-private-key}
          INIT_SEAFILE_ADMIN_EMAIL=${ph.seafile-admin-email}
          INIT_SEAFILE_ADMIN_PASSWORD=${ph.seafile-admin-password}
          S3_KEY_ID=${ph.seafile-s3-key-id}
          S3_SECRET_KEY=${ph.seafile-s3-secret}
        '';
        restartUnits = [ "podman-seafile.service" ];
      };
    };

    # ── Containers ──
    virtualisation.podman.enable = true;
    virtualisation.oci-containers.backend = "podman";

    systemd.tmpfiles.rules = [
      "d /var/lib/seafile 0750 root root -"
      "d /var/lib/seafile/mysql 0750 root root -"
      "d /var/lib/seafile/data 0750 root root -"
    ];

    # The containers' network; they find each other by name (db, redis)
    systemd.services.podman-network-seafile = {
      description = "Podman network for Seafile";
      before = units;
      requiredBy = units;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = "${podman} network exists seafile || ${podman} network create seafile";
    };

    virtualisation.oci-containers.containers = {
      seafile-db = {
        image = "docker.io/library/mariadb:10.11";
        cmd = [
          "--innodb-buffer-pool-size=32M"
          "--innodb-log-buffer-size=4M"
          "--performance-schema=OFF"
          "--max-connections=30"
          "--table-open-cache=200"
          "--key-buffer-size=4M"
        ];
        environment = {
          MYSQL_LOG_CONSOLE = "true";
          MARIADB_AUTO_UPGRADE = "1";
        };
        environmentFiles = [ config.sops.templates."seafile-db.env".path ];
        volumes = [ "/var/lib/seafile/mysql:/var/lib/mysql" ];
        networks = [ "seafile" ];
        extraOptions = [
          "--network-alias=db"
          "--memory=192m"
          "--health-cmd=/usr/local/bin/healthcheck.sh --connect --innodb_initialized"
          "--health-interval=20s"
          "--health-start-period=30s"
          "--health-retries=10"
        ];
        # The unit is up only once the database answers, so Seafile (dependsOn)
        # starts after it
        podman.sdnotify = "healthy";
      };

      seafile-redis = {
        image = "docker.io/library/redis:7-alpine";
        cmd = [ "redis-server" "--maxmemory" "32mb" "--maxmemory-policy" "allkeys-lru" "--save" "" ];
        networks = [ "seafile" ];
        extraOptions = [ "--network-alias=redis" "--memory=64m" ];
      };

      seafile = {
        image = "docker.io/seafileltd/seafile-pro-mc:13.0-latest";
        dependsOn = [ "seafile-db" "seafile-redis" ];
        ports = [ "${cfg.listenAddress}:8000:80" ];
        volumes = [ "/var/lib/seafile/data:/shared" ];
        networks = [ "seafile" ];
        environment = {
          SEAFILE_MYSQL_DB_HOST = "db";
          SEAFILE_MYSQL_DB_USER = "seafile";
          SEAFILE_MYSQL_DB_CCNET_DB_NAME = "ccnet_db";
          SEAFILE_MYSQL_DB_SEAFILE_DB_NAME = "seafile_db";
          SEAFILE_MYSQL_DB_SEAHUB_DB_NAME = "seahub_db";
          SEAFILE_SERVER_PROTOCOL = "https";
          TIME_ZONE = "UTC";
          ENABLE_SEADOC = "false";
          CACHE_PROVIDER = "redis";
          REDIS_HOST = "redis";
          REDIS_PORT = "6379";

          # Files in S3 (keys in seafile.env)
          SEAF_SERVER_STORAGE_TYPE = "s3";
          S3_COMMIT_BUCKET = cfg.s3.buckets.commit;
          S3_FS_BUCKET = cfg.s3.buckets.fs;
          S3_BLOCK_BUCKET = cfg.s3.buckets.block;
          S3_HOST = cfg.s3.host;
          S3_AWS_REGION = cfg.s3.region;
          S3_USE_HTTPS = "true";
          S3_USE_V4_SIGNATURE = "true";
          S3_PATH_STYLE_REQUEST = "true";
        };
        environmentFiles = [ config.sops.templates."seafile.env".path ];
        extraOptions = [ "--memory=1g" ];
      };
    };

    # ── No full-text search ──
    # There's no search engine (Elasticsearch alone wants 2 GB of RAM), and
    # with indexing on, seafevents would try one every 10 minutes and log
    # errors. File names stay searchable.
    #
    # seafevents.conf is written by Seafile itself on its first start (an
    # existing config folder would make it skip its setup, so it can't be
    # written beforehand). Before every start, and once it appears after the
    # first start (seafile-search-off.path), indexing is switched off; in the
    # latter case Seafile is restarted, once it has finished setting up.
    systemd.services.podman-seafile.preStart = "${searchOff} || true";

    systemd.paths.seafile-search-off = {
      wantedBy = [ "multi-user.target" ];
      pathConfig.PathExists = seafeventsConf;
    };
    systemd.services.seafile-search-off = {
      description = "Switch off Seafile's full-text indexing (no search engine)";
      serviceConfig.Type = "oneshot";
      script = ''
        # Already off: nothing to do (also on every later boot)
        ${searchOff} || exit 0
        # Changed: restart Seafile to apply, after its first-time setup
        # (it answers on port 8000 once it's done), at most 10 minutes
        for _ in $(seq 120); do
          ${pkgs.curl}/bin/curl -so /dev/null http://${cfg.listenAddress}:8000/ && break
          sleep 5
        done
        systemctl restart podman-seafile.service
      '';
    };

    # ── Backup (services.backup-custom, docs/backups.md) ──
    # Nightly: a consistent dump of all three databases (one transaction,
    # no locks), plus Seafile's config and seahub-data (avatars, custom logo).
    # Logs and caches stay out. Restoring is by hand: docs/backups.md.
    services.backup-custom = lib.mkIf cfg.backup {
      paths = [
        "/var/backup/seafile"
        "/var/lib/seafile/data/seafile/conf"
        "/var/lib/seafile/data/seafile/seahub-data"
      ];
      prepareCommand = ''
        set -euo pipefail   # a failed dump must not replace the last good one
        install -d -m 700 /var/backup/seafile
        ${podman} exec seafile-db sh -c \
          'exec mariadb-dump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction --routines --databases ccnet_db seafile_db seahub_db' \
          > /var/backup/seafile/databases.sql.new
        mv /var/backup/seafile/databases.sql.new /var/backup/seafile/databases.sql
      '';
    };

    # Published on the private address: start once the network is up
    systemd.services.podman-seafile = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
    };

    # Only xraya's Caddy, over the private network
    networking.firewall.interfaces.${cfg.privateInterface}.allowedTCPPorts = [ 8000 ];
  };
}
