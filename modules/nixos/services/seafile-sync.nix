# Folders in iztiev's home kept in sync with Seafile libraries on freya, each
# folder its own library of the same name (~/Documents ↔ "Documents",
# ~/Music ↔ "Music"), shared by every machine that lists it: a change on one
# shows up on the others.
#
# Seafile's command-line client (seaf-cli / seaf-daemon, no GUI), as user
# services of iztiev:
#   seafile-daemon          the sync daemon, running while the user's
#                           services run (gaia: always, it lingers)
#   seafile-sync-<folder>   once per folder: finds the library by name
#                           (creates it on the first machine), connects the
#                           folder to it; retries every minute until the
#                           server answers
# Its state: ~/.ccnet (seaf-cli's default, so `seaf-cli status` just works)
# and ~/.local/share/seafile. Taking a folder out of the list doesn't
# disconnect it: seaf-cli desync -d ~/<folder>.
#
# When it syncs: a local change goes up within seconds; the other machines
# ask the server about every 30 s, so they have it within about half a minute.
#
# Secrets, secrets/seafile-sync.yaml: seafile-url, seafile-user, seafile-token
# (an API token of that account, from POST <url>/api2/auth-token/ with its
# username and password). Until the token is set ("none"), setup waits and
# nothing syncs. The token never expires, but changing the account's password
# deletes it and the machines' sync tokens: then put a new one in, rebuild,
# and on each machine, per folder: seaf-cli desync -d ~/<folder>, then
# systemctl --user restart seafile-sync-<folder>.
#
# A folder that already has files: they are merged into the library; a file
# that differs on both sides is kept twice (one marked SFConflict). Deleted
# or overwritten files stay in the library's history on the server (Seafile:
# the library's "History"), so a mistake on one machine can be undone.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.seafile-sync;
  seafile = pkgs.seafile-shared;
  secret = { sopsFile = ../../../secrets/seafile-sync.yaml; owner = "iztiev"; mode = "0400"; };
  s = config.sops.secrets;

  unitName = folder: "seafile-sync-${lib.toLower folder}";

  setupService = folder: {
    description = "Connect ~/${folder} to the Seafile library \"${folder}\"";
    wantedBy = [ "default.target" ];
    requires = [ "seafile-daemon.service" ];
    after = [ "seafile-daemon.service" ];
    unitConfig = {
      ConditionUser = "iztiev";
      # Until it succeeds, again every minute (server not reachable yet,
      # token not set yet)
      StartLimitIntervalSec = 0;
    };
    path = [ seafile pkgs.curl pkgs.jq pkgs.coreutils pkgs.gnugrep ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = 60;
    };
    script = ''
      name=${lib.escapeShellArg folder}
      dir="$HOME/$name"
      mkdir -p "$dir"

      # The daemon answers once it is up
      for _ in $(seq 30); do seaf-cli list >/dev/null 2>&1 && break; sleep 1; done

      # Already connected: nothing to do (every later start)
      if seaf-cli list 2>/dev/null | grep -qE "[[:space:]]$dir\$"; then
        echo "$dir is synced"
        exit 0
      fi

      url=$(cat ${s.seafile-url.path})
      user=$(cat ${s.seafile-user.path})
      token=$(cat ${s.seafile-token.path})
      if [ "$token" = none ]; then
        echo "No Seafile token yet (secrets/seafile-sync.yaml): waiting" >&2
        exit 1
      fi
      api() { curl -sS --fail -H "Authorization: Token $token" "$@"; }

      # The library by name, owned by this account; created if missing
      id=$(api "$url/api2/repos/?type=mine" \
        | jq -r --arg n "$name" '[.[] | select(.name == $n)][0].id // empty')
      if [ -z "$id" ]; then
        id=$(api --data-urlencode "name=$name" "$url/api2/repos/" | jq -er .repo_id)
        echo "Created the library $name ($id)"
      fi

      seaf-cli sync -l "$id" -s "$url" -u "$user" -T "$token" -d "$dir"
      echo "$dir connected to $name ($id)"
    '';
  };
in
{
  options.services.seafile-sync = {
    folders = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9][A-Za-z0-9_-]*");
      default = [ ];
      example = [ "Documents" "Music" ];
      description = ''
        Folders in iztiev's home to keep in sync, each with the Seafile library
        of the same name (created on the first machine if it doesn't exist).
      '';
    };
  };

  config = lib.mkIf (cfg.folders != [ ]) {
    sops.secrets = {
      seafile-url = secret;
      seafile-user = secret;
      seafile-token = secret;
    };

    environment.systemPackages = [ seafile ];   # seaf-cli status, list, ...

    systemd.user.services = {
      seafile-daemon = {
        description = "Seafile sync daemon";
        wantedBy = [ "default.target" ];
        unitConfig.ConditionUser = "iztiev";
        path = [ seafile ];
        # seaf-cli init, once: the config folder and where seafile-data lives
        preStart = ''
          if [ ! -e "$HOME/.ccnet/seafile.ini" ]; then
            rm -rf "$HOME/.ccnet"
            mkdir -p "$HOME/.local/share/seafile"
            seaf-cli init -d "$HOME/.local/share/seafile"
          fi
        '';
        # In the foreground (seaf-cli start would detach it): the same
        # arguments seaf-cli start uses
        script = ''
          exec seaf-daemon -c "$HOME/.ccnet" \
            -d "$HOME/.local/share/seafile/seafile-data" \
            -w "$HOME/.local/share/seafile/seafile"
        '';
        serviceConfig = {
          Restart = "on-failure";
          RestartSec = 10;
        };
      };
    } // lib.listToAttrs (map (f: lib.nameValuePair (unitName f) (setupService f)) cfg.folders);
  };
}
