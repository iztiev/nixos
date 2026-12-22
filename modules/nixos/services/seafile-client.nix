# Seafile's command-line client (seaf-cli / seaf-daemon), as shell snippets
# for systemd services: not a module, a function used by seafile-sync.nix
# (folders in iztiev's home) and kavita-server.nix (the Books library).
#
#   confDir, dataDir  the client's config folder (seaf-cli -c) and the folder
#                     holding seafile-data; shell words, so "$HOME/..." works
#   secrets           paths of the url, user and token files
#                     (secrets/seafile-sync.yaml)
{ lib, pkgs }:
let
  seafile = pkgs.seafile-shared;
in
{
  inherit seafile;
  path = [ seafile pkgs.curl pkgs.jq pkgs.coreutils pkgs.gnugrep ];

  # seaf-cli init, once: the config folder and where seafile-data lives
  init = { confDir, dataDir }: ''
    if [ ! -e "${confDir}/seafile.ini" ]; then
      rm -rf "${confDir}"
      mkdir -p "${dataDir}"
      seaf-cli init -c "${confDir}" -d "${dataDir}"
    fi
  '';

  # In the foreground (seaf-cli start would detach it): the same arguments
  # seaf-cli start uses
  daemon = { confDir, dataDir }: ''
    exec seaf-daemon -c "${confDir}" \
      -d "${dataDir}/seafile-data" \
      -w "${dataDir}/seafile"
  '';

  # Connects a folder to the library of a name, owned by the account (created
  # if missing); nothing to do if it is connected already. Exits 1 while the
  # token isn't set, so a service retries.
  connect = { confDir, library, dir, secrets }: ''
    name=${lib.escapeShellArg library}
    dir=${dir}
    mkdir -p "$dir"

    # The daemon answers once it is up
    for _ in $(seq 30); do seaf-cli list -c "${confDir}" >/dev/null 2>&1 && break; sleep 1; done

    # Already connected: nothing to do (every later start)
    if seaf-cli list -c "${confDir}" 2>/dev/null | grep -qE "[[:space:]]$dir\$"; then
      echo "$dir is synced"
      exit 0
    fi

    url=$(cat ${secrets.url})
    user=$(cat ${secrets.user})
    token=$(cat ${secrets.token})
    if [ "$token" = none ]; then
      echo "No Seafile token yet (secrets/seafile-sync.yaml): waiting" >&2
      exit 1
    fi
    api() { curl -sS --fail -H "Authorization: Token $token" "$@"; }

    id=$(api "$url/api2/repos/?type=mine" \
      | jq -r --arg n "$name" '[.[] | select(.name == $n)][0].id // empty')
    if [ -z "$id" ]; then
      id=$(api --data-urlencode "name=$name" "$url/api2/repos/" | jq -er .repo_id)
      echo "Created the library $name ($id)"
    fi

    seaf-cli sync -c "${confDir}" -l "$id" -s "$url" -u "$user" -T "$token" -d "$dir"
    echo "$dir connected to $name ($id)"
  '';
}
