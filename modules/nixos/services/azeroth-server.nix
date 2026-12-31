# A private WoW 3.3.5a server (AzerothCore with playerbots), on rhea: one
# player, the rest of the world is bots.
#
# Built and configured by the scripts of
# https://github.com/lathcf/azerothcore-playerbots-docker-automated, in a
# clone at ~/Games/azeroth (rev below). Nix brings what surrounds them: the
# `azeroth` command, the settings (.env), our game module
# (azeroth/mod.cpp), start and stop, the daily backup. The clone and
# the container volumes are mutable state, outside Nix.
#
#   azeroth setup           install, or apply a change made here (new rev,
#                           settings, characters): compiles for an hour or
#                           more, so in tmux. Only by hand: nixos-rebuild
#                           never compiles or restarts the server.
#   azeroth start | stop | status | logs | console
#   wow                     the tmux session "wow" for these: attach, or create it
#   azeroth backup | restore <file>
#   azeroth addons          pack the client's addons as they are now, local changes
#                           included, into client-dist/client-addons.zip, to unzip
#                           in another World of Warcraft folder. The standard set
#                           for a first install: fetch-client-addons.sh there.
# Never `docker compose down -v` in there: it deletes the characters.
#
# Rootless Podman, though the scripts are written for Docker. What it takes:
#   userns keep-id      containers' user 1000 is iztiev, so the container and
#                       the scripts both write env/dist/etc and logs. MySQL
#                       stays in the default mapping, on its own volume.
#   PODMAN_USERNS       the same for the scripts' `docker run ... chown`
#   AC_GID (patched in) iztiev's group is 100, taken in the Ubuntu image
#   COMPOSE_PARALLEL_LIMIT=1  else each image compiles the server at once
#   build-jobs.patch    8 compiler processes instead of nproc + 1 = 17, for
#                       32 GB without disk swap. Limiting the CPUs doesn't
#                       help: containers reset an inherited CPU affinity.
#   starting-skillbars.patch  not about Podman: one SQL file of
#                       mod-individual-progression still has the table columns
#                       from before the core's 2026-12-08 change, which stops
#                       the database import. Drop it once a new rev fixes that.
#   pruneFilters        podman-prune would delete the finished one-shot
#                       containers with their images, and the next start would
#                       have to compile them again
#
# The start/stop unit is a system one, running as iztiev, ordered after his
# user manager: at shutdown the server stops first (it gets up to 10
# minutes to save) and only then the user manager with the containers and Podman.
#
# Network: 3724 (login) and 8085 (world). Nothing is opened in the firewall
# here: the host opens them for the home network, while the mesh VPN needs
# nothing (tailscale0 is trusted). The login server sends every client on to
# `address`, so clients must be able to reach that one. MySQL is on 127.0.0.1.
# In the client: set realmlist <address>
#
# Limits (cpuset, memory) hold for the running containers, not for the
# compilation, which build-jobs.patch limits. Pinning to cores needs the cpuset
# controller in the user's cgroup, which systemd doesn't delegate by itself
# (user@ below); on rhea that took effect with the rebuild, without a reboot.
#
# Secret, in secrets/hosts/<host>.yaml: azeroth-db-password, letters and digits
# only (it ends up in shell, SQL and ;-separated strings). MySQL keeps the one
# it was created with: changing the secret later breaks the connection.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.azeroth-server;
  user = "iztiev";
  uid = "1000";
  root = "/home/${user}/Games/azeroth";
  client = "/home/${user}/Games/World of Warcraft 3.3.5a";
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";

  repo = "https://github.com/lathcf/azerothcore-playerbots-docker-automated";
  rev = "0dad07ce3e762a93040cee04e7ceb847d89be52e";   # 2026-12-22

  # The compose project is named after its directory, azerothcore-wotlk
  projectLabel = "com.docker.compose.project=azerothcore-wotlk";

  placeholder = ''"@characters@"'';
  moduleSource = builtins.readFile ./azeroth/mod.cpp;
  gameModule = pkgs.writeText "mod.cpp" (builtins.replaceStrings
    [ placeholder ]
    [ (lib.concatMapStringsSep ", " (c: ''"${c}"'') cfg.characters) ]
    moduleSource);

  # Percent of each faction's bots per level bracket: 1-9, 10-19 ... 70-79, 80.
  # Few where the player levels, or they kill every quest mob; the rest wait at the top.
  # setup.sh turns on gathering bots at the player's own level, which this replaces.
  # Module options as the server reads them from the environment: "Range1.Pct" is RANGE_1__PCT.
  botBrackets = [ 2 4 5 5 5 7 12 20 40 ];
  botBracketEnv = assert lib.foldl' (a: b: a + b) 0 botBrackets == 100;
    {
      AC_PLAYERBOTS_LEVEL_BRACKETS_DYNAMIC_USE_DYNAMIC_DISTRIBUTION = "0";
      # Bots moved per step. More, and saving them holds up the database: logins hang for a minute.
      AC_PLAYERBOTS_LEVEL_BRACKETS_FLAGGED_PROCESS_LIMIT = "2";
    }
    // lib.mergeAttrsList (lib.concatMap (faction: lib.imap1 (i: pct: {
      "AC_PLAYERBOTS_LEVEL_BRACKETS_${faction}_RANGE_${toString i}__PCT" = toString pct;
    }) botBrackets) [ "ALLIANCE" "HORDE" ]);

  keepId = { userns_mode = "keep-id:uid=1000,gid=1000"; };
  pinned = lib.optionalAttrs (cfg.cpuset != null) { inherit (cfg) cpuset; };
  memoryLimit = limit: lib.optionalAttrs (limit != null) { mem_limit = limit; };
  composePodman = (pkgs.formats.yaml { }).generate "docker-compose.podman.yml" {
    services = {
      ac-database = pinned // memoryLimit cfg.memory.database;
      ac-db-import = keepId // pinned;
      ac-client-data-init = keepId;
      ac-authserver = keepId // pinned;
      ac-worldserver = keepId // pinned // memoryLimit cfg.memory.world // {
        # Over worldserver.conf, for settings the project's .env doesn't have.
        # Gear doesn't wear out, for anyone.
        environment = {
          AC_DURABILITY_LOSS_ON_DEATH = "0";
          AC_DURABILITY_LOSS_ON_SPIRIT_RESURRECT = "0";
          AC_DURABILITY_LOSS_CHANCE_DAMAGE = "0";
          AC_DURABILITY_LOSS_CHANCE_ABSORB = "0";
          AC_DURABILITY_LOSS_CHANCE_PARRY = "0";
          AC_DURABILITY_LOSS_CHANCE_BLOCK = "0";
          # Raids reset every day, like heroics, for everyone: a tenth of 7 days, which the core
          # rounds up to its minimum of one day.
          AC_RATE_INSTANCE_RESET_TIME = "0.1";
          # Death knights: once the account has a level 80 character (default 55).
          # They start in WotLK (IP_DK_START_STAGE, 13 by default).
          AC_CHARACTER_CREATING_MIN_LEVEL_FOR_HEROIC_CHARACTER = "80";
          # With more than 25 characters in a zone, bots included, mobs and quest objects
          # come back faster: twice as fast with 50, down to 10 seconds.
          AC_RESPAWN_DYNAMIC_RATE_CREATURE = "25";
          AC_RESPAWN_DYNAMIC_RATE_GAME_OBJECT = "25";
          # Mobs notice characters from the normal 20 yards at the same level. For everyone, bots too.
          AC_RATE_CREATURE_AGGRO = "1";
          # Outside dungeons mobs give up this many yards from where they were pulled (normally 30), once nobody
          # has hit them for 11 to 17 seconds. For everyone, bots too. 0 = only when out of sight.
          AC_CREATURE_LEASH_RADIUS = "80";
          # Mobs and players in the open world are seen from 120 yards; the project sets 80 for the
          # sake of the bots. Up to 250, but each bot sees further too.
          AC_VISIBILITY_DISTANCE_CONTINENTS = "120";
          # Shooting and throwing use nothing up, for anyone. Some ammunition has to be there.
          AC_INFINITE_AMMO_ENABLED = "1";
          # Auction house bot (on once AHBOT_GUIDS is set): Vanilla items only, TBC's begin at id 21840.
          # At the next expansion raise it, for WotLK 200000.
          AC_AUCTION_HOUSE_BOT_LISTED_ITEM_IDRESTRICT_ENABLED = "true";
          AC_AUCTION_HOUSE_BOT_LISTED_ITEM_IDRESTRICT_MAX_ITEM_ID = "21839";
          # Prospecting and milling raise their professions too, for anyone: off by default
          AC_SKILL_CHANCE_PROSPECTING = "1";
          AC_SKILL_CHANCE_MILLING = "1";
          # Battlegrounds give x2 experience like everything else, for anyone
          AC_RATE_XP_BATTLEGROUND_KILL_AV = "2";
          AC_RATE_XP_BATTLEGROUND_KILL_WSG = "2";
          AC_RATE_XP_BATTLEGROUND_KILL_AB = "2";
          AC_RATE_XP_BATTLEGROUND_KILL_EOTS = "2";
          AC_RATE_XP_BATTLEGROUND_KILL_SOTA = "2";
          AC_RATE_XP_BATTLEGROUND_KILL_IC = "2";
          AC_RATE_XP_BATTLEGROUND_BONUS = "2";
        } // botBracketEnv;
      };
    };
  };

  # `docker` is Podman here even inside a dev shell that brings real Docker
  dockerShim = pkgs.writeShellScriptBin "docker" ''exec podman "$@"'';

  azeroth = pkgs.writeShellApplication {
    name = "azeroth";
    runtimeInputs = [ dockerShim config.virtualisation.podman.package ] ++ (with pkgs; [
      docker-compose bash git gawk gnused gnugrep coreutils findutils gnutar gzip
      iproute2 hostname openssl curl unzip zip p7zip
    ]);
    text = ''
      root=${root}
      ac=$root/azerothcore-wotlk
      if [ "$(id -un)" != ${user} ]; then echo "Run as ${user}." >&2; exit 1; fi

      export PATH="/run/wrappers/bin:$PATH"   # newuidmap
      export XDG_RUNTIME_DIR=/run/user/${uid}
      export DOCKER_HOST=unix:///run/user/${uid}/podman/podman.sock
      export PODMAN_COMPOSE_PROVIDER=${lib.getExe pkgs.docker-compose}
      export PODMAN_COMPOSE_WARNING_LOGS=false
      export PODMAN_USERNS=keep-id:uid=1000,gid=1000
      export COMPOSE_PARALLEL_LIMIT=1
      export AC_GID=1000

      installed() { [ -f "$root/.installed" ]; }
      need_installed() { installed || { echo "Not installed: azeroth setup" >&2; exit 1; }; }

      # .env: the project's example with our values over it
      write_env() {
        local line key
        install -m 0600 .env.example .env
        while IFS= read -r line; do
          [ -n "$line" ] || continue
          key=''${line%%=*}
          sed -i "/^$key=/d" .env
          printf '%s\n' "$line" >> .env
        done < ${config.sops.templates."azeroth.env".path}
      }

      setup() {
        [ -d "$root/.git" ] || git clone ${repo} "$root"
        cd "$root"
        git cat-file -e ${rev} 2>/dev/null || git fetch origin ${rev}
        # The two scripts we patch, back to their originals and patched again
        git checkout -q -- setup.sh update.sh
        git checkout -q --detach ${rev}
        git apply ${./azeroth/scripts.patch}
        # Applied by setup.sh itself, with the project's own core patches
        install -m 0644 ${./azeroth/build-jobs.patch} patches/9000-build-jobs.patch
        install -m 0644 ${./azeroth/starting-skillbars.patch} patches/9001-starting-skillbars.patch
        install -m 0644 ${./azeroth/enemy-immunity.patch} patches/9002-enemy-immunity.patch
        install -m 0644 ${composePodman} docker-compose.podman.yml
        # Not cp -a: directories from the Nix store are read-only
        install -Dm 0644 ${gameModule} modules/mod-double-damage/src/mod.cpp
        install -Dm 0644 ${./azeroth/recipes.h} modules/mod-double-damage/src/recipes.h
        install -Dm 0644 ${./azeroth/windfury.sql} modules/mod-double-damage/data/sql/db-world/mod_double_damage_windfury.sql
        install -Dm 0644 ${./azeroth/start-bag.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_start_bag.sql
        install -Dm 0644 ${./azeroth/drakefire.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_drakefire.sql
        install -Dm 0644 ${./azeroth/mind-flay.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_mind_flay.sql
        install -Dm 0644 ${./azeroth/riding.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_riding.sql
        install -Dm 0644 ${./azeroth/heirlooms.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_heirlooms.sql
        install -Dm 0644 ${./azeroth/heirloom-set.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_heirloom_set.sql
        install -Dm 0644 ${./azeroth/heirloom-classes.sql} modules/mod-double-damage/data/sql/db-world/zz_double_damage_heirloom_classes.sql
        write_env
        ./setup.sh
        touch .installed
      }

      # Only reads the client's folder
      pack_addons() {
        local client="${client}" zip=$root/client-dist/client-addons.zip count
        if [ ! -d "$client/Interface/AddOns" ]; then
          echo "No client addons: $client/Interface/AddOns is missing." >&2
          exit 1
        fi
        mkdir -p "$root/client-dist"
        cd "$client"
        echo "Packing $client/Interface/AddOns"
        echo "Left out: hidden files (.git, .svn, ...), editor and backup leftovers (*~ *.bak *.orig *.rej *.swp *.tmp)"
        # Under another name first: a failed run leaves the old archive alone
        rm -f "$zip.tmp"
        zip -qr "$zip.tmp" Interface/AddOns -x '*/.*' '*~' '*.bak' '*.orig' '*.rej' '*.swp' '*.tmp'
        mv -f "$zip.tmp" "$zip"
        count=$(find Interface/AddOns -mindepth 2 -maxdepth 2 -name '*.toc' -printf '%h\n' | sort -u | wc -l)
        echo "$zip: $(du -h "$zip" | cut -f1), $count addons"
      }

      case "''${1:-}" in
        setup) setup ;;
        start)
          need_installed
          cd "$ac"
          docker compose up -d --no-build   # missing images: an error, not a compilation
          ;;
        stop)
          need_installed
          "$root/stop.sh" 600   # seconds to save; killed after that, losing what is queued
          ;;
        backup)
          need_installed
          umask 077
          "$root/backup.sh"
          ;;
        restore)
          need_installed
          exec "$root/restore.sh" "''${@:2}"
          ;;
        addons) pack_addons ;;
        status) cd "$ac"; exec docker compose ps -a ;;
        logs) cd "$ac"; exec docker compose logs -f --tail 200 ac-worldserver ;;
        console)
          echo "Leave with Ctrl-P Ctrl-Q; Ctrl-C stops the server."
          exec docker attach ac-worldserver
          ;;
        *)
          echo "azeroth setup | start | stop | status | logs | console | backup | restore <file> | addons" >&2
          exit 1
          ;;
      esac
    '';
  };

  # Like multiclaude (home-manager/ai): the session survives a disconnect
  wow = pkgs.writeShellApplication {
    name = "wow";
    runtimeInputs = [ pkgs.tmux ];
    text = ''
      if ! tmux has-session -t "=wow" 2>/dev/null; then
        tmux new-session -d -s wow -c "$HOME"
      fi
      if [ -n "''${TMUX:-}" ]; then
        exec tmux switch-client -t "=wow"
      else
        exec tmux attach-session -t "=wow"
      fi
    '';
  };
in
{
  options.services.azeroth-server = {
    enable = lib.mkEnableOption "the private WoW 3.3.5a server (AzerothCore with playerbots)";

    address = lib.mkOption {
      type = lib.types.str;
      example = "192.168.100.100";
      description = "This host's IPv4 that the clients can reach: the world server's address, as given to them.";
    };

    characters = lib.mkOption {
      type = lib.types.nonEmptyListOf (lib.types.strMatching "[A-Za-z]{2,12}");
      example = [ "iztiev" ];
      description = ''
        Characters that get the bonuses of azeroth/mod.cpp, in any
        case. Compiled in: a change needs `azeroth setup`.
      '';
    };

    cpuset = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "4-7,12-15";
      description = "CPUs the server may use, as in lscpu -e; null: all. Applied by `azeroth setup`.";
    };

    memory = lib.genAttrs [ "world" "database" ] (name: lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "10g";
      description = ''
        Most memory for the ${name} container, which is killed if it needs more;
        null: no limit. The database's must be well over DB_BUFFER_POOL_SIZE.
        Applied by `azeroth setup`.
      '';
    });

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = { MAX_RANDOM_BOTS = "500"; };
      description = "Changes to the project's .env.example. Applied by `azeroth setup`.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.podman-custom.enable;
        message = "services.azeroth-server runs on services.podman-custom.";
      }
      {
        assertion = lib.hasInfix placeholder moduleSource;
        message = "azeroth/mod.cpp: no ${placeholder} to put the characters in.";
      }
    ];

    services.azeroth-server.settings = lib.mapAttrs (_: lib.mkDefault) {
      SERVER_TZ = "Asia/Almaty";
      LAN_IP = cfg.address;
      PUBLIC_REALM_ADDRESS = "";
      COMPOSE_FILE = "docker-compose.yml:docker-compose.override.yml:../docker-compose.podman.yml";

      MAX_RANDOM_BOTS = "500";
      MAP_UPDATE_THREADS = "4";
      PRELOAD_MAP_GRIDS = "0";          # 1 takes about 9 GB of RAM at start
      DB_BUFFER_POOL_SIZE = "2G";
      DB_BUFFER_POOL_INSTANCES = "2";
      DB_IO_CAPACITY = "2000";          # NVMe
      DB_IO_CAPACITY_MAX = "4000";

      # For everyone, bots included. The player's own x6 for looted money,
      # quest money, gray items and vendor sales, x5 reputation and x3 honor are in mod.cpp.
      # The player gets x2 with heirlooms too: mod.cpp takes their bonus out. A hunter's pet gets
      # the player's XP times its own rate.
      XP_KILL_RATE = "2";
      XP_QUEST_RATE = "2";
      XP_EXPLORE_RATE = "2";
      XP_PET_RATE = "1";
      REST_INGAME_RATE = "1.5";
      REST_OFFLINE_TAVERN_RATE = "1.5";
      REST_OFFLINE_WILDERNESS_RATE = "1.5";
      MONEY_DROP_RATE = "1";
      REPUTATION_RATE = "1";
      HONOR_RATE = "1";

      IP_ENABLE = "1";
      ERATALENTS_ENABLE = "1";
      IP_MANUAL_ERA_ADVANCE = "1";
      # Draenei and blood elves from the start, in Vanilla like everyone else:
      # shamans for the Alliance, paladins for the Horde
      IP_TBC_RACES_UNLOCK = "0";
      IP_TBC_RACES_START = "0";
      RAIDROSTER_ENABLE = "1";          # a fixed set of bots for raids

      WGBOTS_ENABLE = "0";              # no PvP
      ARENAROSTER_ENABLE = "0";
      # Auction house bot: the guid (acore_characters.characters) of a character made only for it,
      # never one that is played nor a bot. Empty = off. Set it in the host's settings.
      AHBOT_GUIDS = "";
      AHBOT_MAX_ITEMS = "25000";        # listings per house, of three; addons can scan 55000 at most
      CHATTER_ENABLE = "0";
      LORE_ENABLE = "0";
      WEBREG_ADMIN_PASS = "";           # empty: no registration site
      BACKUP_CRON = "0";                # azeroth-backup.timer instead
      BACKUP_KEEP = "14";
    };

    sops.secrets.azeroth-db-password = {
      sopsFile = hostSecrets;
      owner = user;
      mode = "0400";
    };
    sops.templates."azeroth.env" = {
      owner = user;
      mode = "0400";
      content = lib.concatLines (
        lib.mapAttrsToList (k: v: "${k}=${v}") cfg.settings
        ++ [ "DOCKER_DB_ROOT_PASSWORD=${config.sops.placeholder.azeroth-db-password}" ]
      );
    };

    # systemd's own list is cpu, memory and pids
    systemd.services."user@" = lib.mkIf (cfg.cpuset != null) {
      overrideStrategy = "asDropin";
      serviceConfig.Delegate = "cpu cpuset io memory pids";
    };

    services.podman-custom.pruneFilters = [ "label!=${projectLabel}" ];

    environment.systemPackages = [ azeroth wow ];

    systemd.services.azeroth-server = {
      description = "WoW server (AzerothCore)";
      wantedBy = [ "multi-user.target" ];
      wants = [ "user@${uid}.service" ];
      after = [ "user@${uid}.service" ];
      # A rebuild must not stop the game
      restartIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = user;
        # Not installed yet: nothing to do, but active, so that a server
        # installed later is stopped properly at shutdown
        ExecStart = pkgs.writeShellScript "azeroth-start" ''
          [ -f ${root}/.installed ] || exit 0
          exec ${lib.getExe azeroth} start
        '';
        ExecStop = pkgs.writeShellScript "azeroth-stop" ''
          [ -f ${root}/.installed ] || exit 0
          exec ${lib.getExe azeroth} stop
        '';
        TimeoutStartSec = "15min";
        TimeoutStopSec = "12min";   # longer than azeroth stop waits
      };
    };

    systemd.services.azeroth-backup = {
      description = "Back up the WoW server's databases";
      after = [ "azeroth-server.service" ];
      unitConfig.ConditionPathExists = "${root}/.installed";
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStart = "${lib.getExe azeroth} backup";
      };
    };
    # Not Persistent: right after boot the database isn't up yet
    systemd.timers.azeroth-backup = {
      wantedBy = [ "timers.target" ];
      timerConfig.OnCalendar = "04:30";
    };
  };
}
