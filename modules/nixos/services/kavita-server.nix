# Kavita (a reading server for books, comics and manga), on hestia. Its books
# are the Seafile library "Books" on freya, kept in a local folder by the
# Seafile client; Kavita reads that folder. The public side is xraya's Caddy,
# which forwards the site to `listenAddress` over the private network.
#
#   Seafile "Books"  ──seaf-daemon──>  /var/lib/kavita-books/Books  ──>  Kavita
#
# Services:
#   kavita                   Kavita itself (nixpkgs' services.kavita), port 5000
#   kavita-seafile           the Seafile client's daemon, as the kavita user
#   kavita-seafile-books     once: connects the folder to the library (creates
#                            it if missing); retries every minute until the
#                            server answers
#   kavita-rescan (timer)    every 2 minutes: if the books changed, a full
#                            library scan (see there why)
#
# Logins: Kavita's own accounts, by username. A fresh Kavita lets whoever
# comes first register the admin, so kavita-admin does that at once, from the
# secrets (Kavita refuses any registration once a user exists), turns on
# folder watching and adds the library of the books folder. Until the
# password is set, the site must not be published.
#
# Secrets: secrets/hosts/<host>.yaml: kavita-token-key (signs logins,
# `head -c 64 /dev/urandom | base64 -w0`), kavita-admin-password (the admin's
# password; "none" = not set yet); secrets/seafile-sync.yaml: the Seafile
# account (url, user, token), as for services.seafile-sync, whose email is
# also the admin's.
#
# With `backup = true` its database (accounts, reading progress, the library
# setup) is backed up nightly and put back on a fresh install; the books are
# in Seafile.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.kavita-server;
  client = import ./seafile-client.nix { inherit lib pkgs; };
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  user = config.services.kavita.user;
  stateDir = config.services.kavita.dataDir;
  db = "${stateDir}/config/kavita.db";
  dumpDir = "/var/backup/kavita";

  booksRoot = "/var/lib/kavita-books";
  dirs = { confDir = "${booksRoot}/ccnet"; dataDir = "${booksRoot}/seafile"; };

  # Hyphenation: the browser hyphenates by the page's language, and Kavita's
  # page always says English (<html lang="en">; the reader drops the book's
  # own). So Kavita gets its start page with `hyphenate` as the language and
  # hyphenation on for the book text (.reading-section), bind-mounted over
  # the original inside its service: the package itself stays as it is.
  webroot = "${config.services.kavita.package.frontend}/lib/node_modules/kavita-webui/dist/browser";
  indexHtml = pkgs.runCommand "kavita-index-${cfg.hyphenate}.html" { } ''
    sed -e 's|<html lang="en"|<html lang="${cfg.hyphenate}"|' \
      -e 's|</head>|<style>.reading-section, .reading-section * { hyphens: auto !important; }</style></head>|' \
      ${webroot}/index.html > $out
    grep -q '<html lang="${cfg.hyphenate}"' $out && grep -q 'hyphens: auto' $out \
      || { echo "Kavita's index.html changed: the hyphenation patch no longer fits" >&2; exit 1; }
  '';
  seafileSecret = { sopsFile = ../../../secrets/seafile-sync.yaml; owner = user; mode = "0400"; };
  s = config.sops.secrets;
in
{
  options.services.kavita-server = {
    enable = lib.mkEnableOption "Kavita with its books from a Seafile library";

    listenAddress = lib.mkOption {
      type = lib.types.str;
      example = "10.0.0.5";
      description = "Address Kavita listens on (the private network; xraya's Caddy goes there).";
    };

    privateInterface = lib.mkOption {
      type = lib.types.str;
      default = "enp7s0";
      description = "The private network's interface, where port 5000 is opened.";
    };

    library = lib.mkOption {
      type = lib.types.str;
      default = "Books";
      description = "The Seafile library with the books; Kavita sees it as ${booksRoot}/<library>.";
    };

    adminUser = lib.mkOption {
      type = lib.types.str;
      example = "iztiev";
      description = "The admin's username, registered on a fresh Kavita (its password: kavita-admin-password).";
    };

    hyphenate = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[a-z]{2,3}(-[A-Za-z0-9]+)?");
      default = null;
      example = "ru";
      description = ''
        Hyphenate the book text in the reader, by this language's rules (the
        browser's own dictionaries), for every book. null: as Kavita does, none.
      '';
    };

    backup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Back up the database nightly and restore it on a fresh install (needs services.backup-custom).";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets = {
      kavita-token-key.sopsFile = hostSecrets;
      kavita-admin-password = { sopsFile = hostSecrets; owner = user; mode = "0400"; };
      seafile-url = seafileSecret;
      seafile-user = seafileSecret;
      seafile-token = seafileSecret;
    };

    services.kavita = {
      enable = true;
      settings.IpAddresses = cfg.listenAddress;
      credentials.token_key = s.kavita-token-key.path;
    };
    # The private address must exist before Kavita binds it
    systemd.services.kavita = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig.BindReadOnlyPaths = lib.mkIf (cfg.hyphenate != null) [ "${indexHtml}:${webroot}/index.html" ];
    };
    networking.firewall.interfaces.${cfg.privateInterface}.allowedTCPPorts = [ 5000 ];

    # The admin, while Kavita has no user yet: registered from the secrets.
    # Once one exists Kavita answers "Not allowed", which is fine. Retries
    # every minute while the password isn't set.
    systemd.services.kavita-admin = {
      description = "Register Kavita's admin (fresh install only)";
      wantedBy = [ "multi-user.target" ];
      requires = [ "kavita.service" ];
      after = [ "kavita.service" ];
      unitConfig.StartLimitIntervalSec = 0;
      path = [ pkgs.curl pkgs.jq pkgs.coreutils ];
      serviceConfig = {
        User = user;
        Type = "oneshot";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 60;
      };
      script = ''
        api=http://${cfg.listenAddress}:${toString config.services.kavita.settings.Port}/api
        for _ in $(seq 60); do curl -sf "$api/health" >/dev/null && break; sleep 2; done

        password=$(cat ${s.kavita-admin-password.path})
        if [ "$password" = none ]; then
          echo "No admin password yet (kavita-admin-password): waiting" >&2
          exit 1
        fi
        body=$(jq -n --arg u ${lib.escapeShellArg cfg.adminUser} --arg e "$(cat ${s.seafile-user.path})" \
          --arg p "$password" '{username: $u, email: $e, password: $p}')
        out=$(mktemp); trap 'rm -f "$out"' EXIT
        code=$(curl -s -o "$out" -w '%{http_code}' -H 'Content-Type: application/json' \
          --data-binary @- "$api/account/register" <<<"$body")
        case "$code" in
          200) echo "Registered the admin ${cfg.adminUser}" ;;
          400) if grep -q 'Not allowed' "$out"; then echo "Kavita has its users already"; exit 0
               else echo "Registration refused: $(head -c 300 "$out")" >&2; exit 1; fi ;;
          *) echo "Kavita answered $code" >&2; exit 1 ;;
        esac

        # Fresh Kavita only (with the new admin's token): folder watching on,
        # so new books show up at once, and the library of the books folder.
        # Kavita reads only books inside a folder of it (one per author), not
        # loose files at its top.
        auth="Authorization: Bearer $(jq -r .token "$out")"
        curl -sf -H "$auth" "$api/settings" | jq '.enableFolderWatching = true' \
          | curl -sf -o /dev/null -H "$auth" -H 'Content-Type: application/json' --data-binary @- "$api/settings"
        echo "Folder watching on"
        # type 2 = Book, file types 2 = EPUB and 3 = PDF, metadata from 2 = Hardcover
        jq -n --arg n ${lib.escapeShellArg cfg.library} --arg f ${lib.escapeShellArg "${booksRoot}/${cfg.library}"} '{
          id: 0, name: $n, type: 2, folders: [$f], fileGroupTypes: [2, 3], excludePatterns: [],
          folderWatching: true, includeInDashboard: true, includeInSearch: true,
          manageCollections: true, manageReadingLists: true, allowScrobbling: false,
          allowMetadataMatching: true, enableMetadata: true, metadataProvider: 2,
          removePrefixForSortName: false, inheritWebLinksFromFirstChapter: false,
          collapseSeriesRelationships: false, defaultLanguage: ""
        }' | curl -sf -o /dev/null -H "$auth" -H 'Content-Type: application/json' --data-binary @- "$api/library/create"
        echo "Created the library ${cfg.library} (${booksRoot}/${cfg.library})"
      '';
    };

    # ── The books: the Seafile library, synced into a folder ──
    environment.systemPackages = [ client.seafile ];   # sudo -u kavita seaf-cli status -c ${booksRoot}/ccnet
    systemd.tmpfiles.rules = [ "d ${booksRoot} 0750 ${user} ${user} - -" ];

    systemd.services.kavita-seafile = {
      description = "Seafile client for Kavita's books";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      path = [ client.seafile ];
      preStart = client.init dirs;
      script = client.daemon dirs;
      serviceConfig = {
        User = user;
        Restart = "on-failure";
        RestartSec = 10;
      };
    };

    systemd.services.kavita-seafile-books = {
      description = "Connect Kavita's books folder to the Seafile library \"${cfg.library}\"";
      wantedBy = [ "multi-user.target" ];
      requires = [ "kavita-seafile.service" ];
      after = [ "kavita-seafile.service" ];
      # Until it succeeds, again every minute
      unitConfig.StartLimitIntervalSec = 0;
      path = client.path;
      serviceConfig = {
        User = user;
        Type = "oneshot";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = 60;
      };
      script = client.connect {
        inherit (dirs) confDir;
        inherit (cfg) library;
        dir = lib.escapeShellArg "${booksRoot}/${cfg.library}";
        secrets = { url = s.seafile-url.path; user = s.seafile-user.path; token = s.seafile-token.path; };
      };
    };

    # New books: Kavita's folder watching alone misses them. On a change in a
    # folder that already holds a series (an author's folder, with a book read
    # before), it rescans that one series only and drops the folder's other
    # books, and its normal library scan then skips the folder as scanned. So:
    # every 2 minutes, if the list of books (names, sizes, times) changed since
    # the last time, a forced scan of the whole library. Unchanged: nothing.
    systemd.services.kavita-rescan = {
      description = "Scan Kavita's library \"${cfg.library}\" when its books changed";
      requires = [ "kavita.service" ];
      after = [ "kavita.service" "kavita-admin.service" ];
      path = [ pkgs.curl pkgs.jq pkgs.coreutils pkgs.findutils ];
      serviceConfig = { User = user; Type = "oneshot"; };
      script = ''
        dir=${lib.escapeShellArg "${booksRoot}/${cfg.library}"}
        state=${booksRoot}/.scanned
        [ -d "$dir" ] || exit 0
        now=$(find "$dir" -mindepth 2 -type f -not -name '.*' -printf '%P\t%s\t%T@\n' | sort | sha256sum | cut -d' ' -f1)
        [ "$now" = "$(cat "$state" 2>/dev/null)" ] && exit 0

        api=http://${cfg.listenAddress}:${toString config.services.kavita.settings.Port}/api
        curl -sf "$api/health" >/dev/null || { echo "Kavita isn't up: next time" >&2; exit 0; }
        password=$(cat ${s.kavita-admin-password.path})
        [ "$password" = none ] && exit 0
        token=$(jq -n --arg u ${lib.escapeShellArg cfg.adminUser} --arg p "$password" '{username: $u, password: $p}' \
          | curl -sf -H 'Content-Type: application/json' --data-binary @- "$api/account/login" | jq -r .token)
        auth="Authorization: Bearer $token"
        id=$(curl -sf -H "$auth" "$api/library/libraries" | jq -r --arg f "$dir" 'first(.[] | select(.folders | index($f))) | .id')
        [ -n "$id" ] && [ "$id" != null ] || { echo "No Kavita library has $dir" >&2; exit 1; }
        curl -sf -o /dev/null -X POST -H "$auth" "$api/library/scan?libraryId=$id&force=true"
        echo "$now" > "$state"
        echo "The books changed: scanning library $id"
      '';
    };
    systemd.timers.kavita-rescan = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnBootSec = "2min"; OnUnitInactiveSec = "2min"; };
    };

    # ── Backup and restore ──
    # Nightly: a consistent copy of the live database (sqlite .backup), which
    # restic then uploads.
    services.backup-custom = lib.mkIf cfg.backup {
      paths = [ dumpDir ];
      prepareCommand = ''
        install -d -m 0700 ${dumpDir}
        if [ -e ${db} ]; then
          ${lib.getExe pkgs.sqlite} ${db} ".backup '${dumpDir}/kavita.db'"
        fi
      '';
    };

    # Fresh install (no database yet): put the latest backup in place before
    # Kavita starts and would create an empty one. No repository or no
    # snapshot yet means starting empty; any other failure stops here, and
    # Kavita doesn't start, rather than start empty and get backed up over the
    # real one.
    systemd.services.kavita-restore = lib.mkIf cfg.backup {
      description = "Restore the Kavita database from the backup (fresh install only)";
      before = [ "kavita.service" ];
      requiredBy = [ "kavita.service" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.ConditionPathExists = "!${db}";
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
        if [ ! -e "$tmp${dumpDir}/kavita.db" ]; then
          echo "The latest backup has no database yet: starting empty"
          exit 0
        fi
        install -d -m 0750 -o ${user} -g ${user} ${stateDir} ${stateDir}/config
        install -m 0600 -o ${user} -g ${user} "$tmp${dumpDir}/kavita.db" ${db}
        echo "Restored ${db} from snapshot $(jq -r 'max_by(.time).short_id' <<<"$snapshots")"
      '';
    };
  };
}
