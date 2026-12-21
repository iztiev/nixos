# ~/Documents of iztiev, kept in sync with one Seafile library ("Documents")
# on freya, shared by every machine that enables this (rhea, thea, gaia): a
# change on one shows up on the others.
#
# Seafile's command-line client (seaf-cli / seaf-daemon, no GUI), as two user
# services of iztiev:
#   seafile-daemon           the sync daemon, running while the user's
#                            services run (gaia: always, it lingers)
#   seafile-documents-setup  once: finds the library by name (creates it on
#                            the first machine), connects ~/Documents to it;
#                            retries every minute until the server answers
# Its state: ~/.ccnet (seaf-cli's default, so `seaf-cli status` just works)
# and ~/.local/share/seafile.
#
# Secrets, secrets/documents.yaml: seafile-url, seafile-user, seafile-token
# (an API token of that account, from POST <url>/api2/auth-token/ with its
# username and password). Until the token is set ("none"), setup waits and
# nothing syncs. The token never expires, but changing the account's password
# deletes it and the machines' sync tokens: then put a new one in, rebuild,
# and on each machine: seaf-cli desync -d ~/Documents, then
# systemctl --user restart seafile-documents-setup.
#
# A folder that already has files: they are merged into the library; a file
# that differs on both sides is kept twice (one marked SFConflict). Deleted
# or overwritten files stay in the library's history on the server (Seafile:
# the library's "History"), so a mistake on one machine can be undone.
{ config, lib, pkgs, ... }:
let
  cfg = config.services.documents-sync;
  seafile = pkgs.seafile-shared;
  secret = { sopsFile = ../../../secrets/documents.yaml; owner = "iztiev"; mode = "0400"; };
  s = config.sops.secrets;
in
{
  options.services.documents-sync = {
    enable = lib.mkEnableOption "~/Documents synced with the Seafile library on freya";

    library = lib.mkOption {
      type = lib.types.str;
      default = "Documents";
      description = "The Seafile library's name; created on the first machine if it doesn't exist.";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets = {
      seafile-url = secret;
      seafile-user = secret;
      seafile-token = secret;
    };

    environment.systemPackages = [ seafile ];   # seaf-cli status, list, ...

    systemd.user.services.seafile-daemon = {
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

    systemd.user.services.seafile-documents-setup = {
      description = "Connect ~/Documents to the Seafile library \"${cfg.library}\"";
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
        dir="$HOME/Documents"
        mkdir -p "$dir"

        # The daemon answers once it is up
        for _ in $(seq 30); do seaf-cli list >/dev/null 2>&1 && break; sleep 1; done

        # Already connected: nothing to do (every later start)
        if seaf-cli list 2>/dev/null | grep -qF "$dir"; then
          echo "$dir is synced"
          exit 0
        fi

        url=$(cat ${s.seafile-url.path})
        user=$(cat ${s.seafile-user.path})
        token=$(cat ${s.seafile-token.path})
        if [ "$token" = none ]; then
          echo "No Seafile token yet (secrets/documents.yaml): waiting" >&2
          exit 1
        fi
        api() { curl -sS --fail -H "Authorization: Token $token" "$@"; }

        # The library by name, owned by this account; created if missing
        id=$(api "$url/api2/repos/?type=mine" \
          | jq -r --arg n ${lib.escapeShellArg cfg.library} '[.[] | select(.name == $n)][0].id // empty')
        if [ -z "$id" ]; then
          id=$(api -d name=${lib.escapeShellArg cfg.library} "$url/api2/repos/" | jq -er .repo_id)
          echo "Created the library ${cfg.library} ($id)"
        fi

        seaf-cli sync -l "$id" -s "$url" -u "$user" -T "$token" -d "$dir"
        echo "$dir connected to ${cfg.library} ($id)"
      '';
    };
  };
}
