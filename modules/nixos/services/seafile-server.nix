# Seafile (file sync, the `domain` site), on freya. The public side is
# xraya's Caddy (web-front.nix), which forwards the site over the Hetzner
# private network to port 8000 here; that port is open only on the private
# interface. The site is also xray's cover site on xraya (xray-server.nix).
#
#   internet ──> xraya :443 xray ──> Caddy ──> 10.0.0.x:8000 (here) ──> seafile
#
# Seafile Pro 13 (free without a license for up to three users), MariaDB,
# Redis and SeaSearch run as Podman containers (Seafile isn't packaged in
# nixpkgs). They share the `seafile` network; only Seafile is published.
#   /var/lib/seafile/mysql      MariaDB
#   /var/lib/seafile/data       Seafile's config and logs (/shared in the container)
#   /var/lib/seafile/seasearch  the search index (rebuilt by Seafile if lost)
#   S3 buckets (s3 below)       the files themselves: commit, fs and block objects
# Full-text search: SeaSearch, a light engine in place of Elasticsearch (which
# alone wants 2 GB of RAM); contents of text, Office and PDF files.
#
# Secrets, in secrets/hosts/<host>.yaml: domain, acme-email,
# seafile-jwt-private-key, seafile-db-password, seafile-db-root-password,
# seafile-admin-email and seafile-admin-password (the last two are used only
# when Seafile starts on an empty data folder), seafile-s3-key-id and
# seafile-s3-secret (the S3 access key and secret key), seasearch-admin-password.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.seafile-server;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  ph = config.sops.placeholder;
  podman = "${config.virtualisation.podman.package}/bin/podman";
  units = map (n: "podman-${n}.service") [ "seafile-db" "seafile-redis" "seafile-seasearch" "seafile" ];

  # SeaSearch's admin, whose user:password (base64) is the token Seafile uses
  seasearchUser = "seafile";

  # Seafile's own config file, written on its first start
  seafeventsConf = "/var/lib/seafile/data/seafile/conf/seafevents.conf";
  # Search settings in seafevents.conf: Elasticsearch indexing off, SeaSearch
  # on, with Office/PDF contents. Exit 0: something changed (Seafile needs a
  # restart); exit 1: nothing changed (already so, or no file yet).
  searchConfig = pkgs.writeShellScript "seafile-search-config" ''
    conf=${seafeventsConf}
    [ -f "$conf" ] || exit 1
    password=$(cat ${config.sops.secrets.seasearch-admin-password.path})
    token=$(printf '%s:%s' ${seasearchUser} "$password" | ${pkgs.coreutils}/bin/base64 -w0)
    changed=1
    set_value() {   # section key value
      if [ "$(${pkgs.crudini}/bin/crudini --get "$conf" "$1" "$2" 2>/dev/null)" != "$3" ]; then
        ${pkgs.crudini}/bin/crudini --set "$conf" "$1" "$2" "$3"
        changed=0
      fi
    }
    set_value "INDEX FILES" enabled false
    set_value SEASEARCH enabled true
    set_value SEASEARCH seasearch_url http://seasearch:4080
    set_value SEASEARCH seasearch_token "$token"
    set_value SEASEARCH interval 10m
    set_value SEASEARCH index_office_pdf true
    exit $changed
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
      "seasearch-admin-password"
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
      # Its first admin, created on its first start (empty index folder)
      "seasearch.env" = {
        content = ''
          SS_FIRST_ADMIN_USER=${seasearchUser}
          SS_FIRST_ADMIN_PASSWORD=${ph.seasearch-admin-password}
        '';
        restartUnits = [ "podman-seafile-seasearch.service" ];
      };
    };

    # ── Containers ──
    virtualisation.podman.enable = true;
    virtualisation.oci-containers.backend = "podman";

    systemd.tmpfiles.rules = [
      "d /var/lib/seafile 0750 root root -"
      # Owned by MariaDB's user in the container, which takes it over on its
      # first start: no owner or mode here, or every boot and rebuild would
      # give it back to root and lock MariaDB out of its own data
      "d /var/lib/seafile/mysql - - - -"
      "d /var/lib/seafile/data 0750 root root -"
      "d /var/lib/seafile/seasearch 0750 root root -"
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
          # Seahub, seaf-server, seafevents and its SeaSearch indexing each keep
          # their own pool; 30 ran out (Seahub: "Too many connections", every
          # page an error). Idle connections cost little; MariaDB's default.
          "--max-connections=151"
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

      # Full-text search engine; index on local disk
      seafile-seasearch = {
        image = "docker.io/seafileltd/seasearch:1.0-latest";
        volumes = [ "/var/lib/seafile/seasearch:/opt/seasearch/data" ];
        networks = [ "seafile" ];
        environment = {
          SS_STORAGE_TYPE = "disk";
          SS_LOG_TO_STDOUT = "true";   # into the journal
          SS_LOG_LEVEL = "info";
        };
        environmentFiles = [ config.sops.templates."seasearch.env".path ];
        extraOptions = [ "--network-alias=seasearch" "--memory=1g" ];
      };

      seafile = {
        image = "docker.io/seafileltd/seafile-pro-mc:13.0-latest";
        dependsOn = [ "seafile-db" "seafile-redis" "seafile-seasearch" ];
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

    # ── Search: SeaSearch ──
    # Seafile has no environment variables for it: the settings go into
    # seafevents.conf, which Seafile writes itself on its first start (an
    # existing config folder would make it skip its setup, so it can't be
    # written beforehand). They are set before every start, and once the file
    # appears after the first start (seafile-search-config.path); in that
    # case Seafile is restarted, once it has finished setting up. Seafile then
    # indexes every 10 minutes.
    systemd.services.podman-seafile.preStart = "${searchConfig} || true";

    systemd.paths.seafile-search-config = {
      wantedBy = [ "multi-user.target" ];
      pathConfig.PathExists = seafeventsConf;
    };
    systemd.services.seafile-search-config = {
      description = "Point Seafile's search at SeaSearch";
      # Stays active after running: a PathExists unit starts its service again
      # whenever it's inactive and the file exists, which looped otherwise
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        # Already set: nothing to do (also on every later boot)
        ${searchConfig} || exit 0
        # Changed: restart Seafile to apply, after its first-time setup: once
        # the login page loads (nginx in the container answers earlier, with
        # an error, so -f), at most 10 minutes
        for _ in $(seq 120); do
          ${pkgs.curl}/bin/curl -sfo /dev/null http://${cfg.listenAddress}:8000/accounts/login/ && break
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

    # ── Restore on a fresh install ──
    # No Seafile config yet (a new or reinstalled server): before Seafile's
    # first start, put the latest backup in place: the databases, Seafile's
    # database user (the dump has only the databases, and Seafile skips its
    # own setup once its config exists), the config and seahub-data. The files
    # are in S3 anyway. No repository or no snapshot yet (the very first
    # install): Seafile starts empty and sets itself up. Any other failure
    # (network, password) stops here and Seafile doesn't start, rather than
    # start empty and get backed up over the real data. docs/backups.md.
    systemd.services.seafile-restore = lib.mkIf cfg.backup {
      description = "Restore Seafile from the backup (fresh install only)";
      before = [ "podman-seafile.service" ];
      requiredBy = [ "podman-seafile.service" ];
      requires = [ "podman-seafile-db.service" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "podman-seafile-db.service" ];
      unitConfig.ConditionPathExists = "!/var/lib/seafile/data/seafile/conf";
      path = [ config.services.backup-custom.restic pkgs.jq pkgs.coreutils pkgs.gnugrep ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "15min";
      };
      script = ''
        # The network may still be coming up: retry for about 2 minutes
        for _ in $(seq 12); do
          rc=0
          snapshots=$(restic-backup snapshots --json --path /var/backup/seafile) || rc=$?
          case $rc in
            0) break ;;
            10) echo "No backup repository yet: Seafile starts empty"; exit 0 ;;
          esac
          sleep 10
        done
        [ "$rc" -eq 0 ] || { echo "Backup repository not readable (restic exit $rc)" >&2; exit 1; }
        if [ "$(jq 'length' <<<"$snapshots")" -eq 0 ]; then
          echo "No backup of Seafile yet: Seafile starts empty"
          exit 0
        fi

        # Seafile's database password goes into SQL below, unescaped
        pw=$(cat ${config.sops.secrets.seafile-db-password.path})
        if grep -q '[\\'"'"']' <<<"$pw"; then
          echo "seafile-db-password contains ' or \\: not supported here" >&2
          exit 1
        fi

        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        restic-backup restore latest --path /var/backup/seafile --target "$tmp"

        mariadb() {
          ${podman} exec -i seafile-db sh -c 'exec mariadb -uroot -p"$MYSQL_ROOT_PASSWORD"'
        }
        # The databases, then Seafile's own user with its password from sops
        mariadb < "$tmp/var/backup/seafile/databases.sql"
        mariadb <<SQL
        CREATE USER IF NOT EXISTS 'seafile'@'%' IDENTIFIED BY '$pw';
        ALTER USER 'seafile'@'%' IDENTIFIED BY '$pw';
        GRANT ALL PRIVILEGES ON ccnet_db.* TO 'seafile'@'%';
        GRANT ALL PRIVILEGES ON seafile_db.* TO 'seafile'@'%';
        GRANT ALL PRIVILEGES ON seahub_db.* TO 'seafile'@'%';
        FLUSH PRIVILEGES;
        SQL

        # Config and seahub-data, last: the config's presence marks it done
        install -d -m 0755 /var/lib/seafile/data/seafile
        if [ -d "$tmp/var/lib/seafile/data/seafile/seahub-data" ]; then
          cp -a "$tmp/var/lib/seafile/data/seafile/seahub-data" /var/lib/seafile/data/seafile/
        fi
        cp -a "$tmp/var/lib/seafile/data/seafile/conf" /var/lib/seafile/data/seafile/
        echo "Restored Seafile from snapshot $(jq -r 'max_by(.time).short_id' <<<"$snapshots")"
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
