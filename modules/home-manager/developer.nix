{ config, lib, pkgs, osConfig, ... }:
let
  link = path: { source = config.lib.file.mkOutOfStoreSymlink path; force = true; };
  template = name: link osConfig.sops.templates.${name}.path;
  registry = "docker.env.liquidvu.com";
in
# roles.developer (modules/nixos/roles/developer.nix): the work Nexus
lib.mkIf osConfig.roles.developer.enable {
  home.file = {
    ".netrc" = template "netrc";
    ".npmrc" = template "npmrc";
    ".config/pip/pip.conf" = template "pip-conf";
  };

  # Logged into the Docker registry (Podman and docker-compose read
  # ~/.docker/config.json, services/podman.nix). Only this registry's entry is
  # set: other logins in the file stay, so `docker login` elsewhere still works.
  home.activation.dockerRegistryLogin = config.lib.dag.entryAfter [ "writeBoundary" ] ''
    auth_file=${osConfig.sops.secrets.nexus-auth.path}
    if [ -r "$auth_file" ]; then
      cfg="$HOME/.docker/config.json"
      $DRY_RUN_CMD install -d -m 700 "$HOME/.docker"
      [ -s "$cfg" ] || echo '{}' > "$cfg"
      tmp=$(mktemp "$HOME/.docker/config.json.XXXXXX")
      ${pkgs.jq}/bin/jq --rawfile auth "$auth_file" \
        '.auths["${registry}"].auth = ($auth | rtrimstr("\n"))' "$cfg" > "$tmp"
      chmod 600 "$tmp"
      $DRY_RUN_CMD mv "$tmp" "$cfg"
    else
      echo "Warning: nexus-auth secret not readable, not logging into ${registry}"
    fi
  '';
}
