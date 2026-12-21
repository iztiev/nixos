# Machines I develop on (rhea, thea, gaia): the work Nexus at
# nexus.env.liquidvu.com for pip and npm, and its Docker registry
# docker.env.liquidvu.com, all as timur.izmagambetov.
#
# Credentials in secrets/developer.yaml (admin, rhea, thea, gaia):
#   nexus-login, nexus-password   the account
#   nexus-auth                    base64 of "login:password" (npm _auth and
#                                 the registry login use this form)
# After changing the password, update both:
#   sops set secrets/developer.yaml '["nexus-password"]' '"<new>"'
#   printf '%s' 'timur.izmagambetov:<new>' | base64 -w0   → into nexus-auth
#
# Home Manager links the files into $HOME and adds the registry login to
# ~/.docker/config.json (home-manager/developer.nix).
#
# Rootless Docker, next to Podman, for projects that need real Docker (their
# configs use Docker's embedded DNS): a per-user daemon on
# $XDG_RUNTIME_DIR/docker.sock, not started at login; the dev shells that use
# it start it (devshells/liquid-gen-apps.nix). The `docker` command and
# DOCKER_HOST stay Podman's outside those shells (services/podman.nix).
{ config, lib, ... }:

with lib;

let
  secret = { sopsFile = ../../../secrets/developer.yaml; owner = "iztiev"; mode = "0400"; };
in
{
  options.roles.developer.enable =
    mkEnableOption "the developer role (work Nexus: pip, npm, Docker registry)";

  config = mkIf config.roles.developer.enable {
    # Prebuilt Linux programs (downloaded tools, binaries in npm/pip packages)
    # run as on other distributions. Python with native builds: the dev shell
    # devshells/dip-liquid-mx.nix (develop dip-liquid-mx).
    programs.nix-ld.enable = true;

    virtualisation.docker.rootless = {
      enable = true;
      setSocketVariable = false; # DOCKER_HOST stays Podman's
    };
    # Started by the dev shells that need it, not at every login
    systemd.user.services.docker.wantedBy = mkForce [ ];

    sops.secrets = {
      nexus-login = secret;
      nexus-password = secret;
      nexus-auth = secret;
    };

    sops.templates = {
      # ~/.netrc: pip (and curl) log into Nexus with it
      "netrc" = {
        owner = "iztiev";
        mode = "0600";
        content = ''
          machine nexus.env.liquidvu.com
          	login ${config.sops.placeholder.nexus-login}
          	password ${config.sops.placeholder.nexus-password}
        '';
      };

      # ~/.config/pip/pip.conf: Nexus as the index (credentials from ~/.netrc)
      "pip-conf" = {
        owner = "iztiev";
        mode = "0600";
        content = ''
          [global]
          index = https://nexus.env.liquidvu.com/repository/pypi-all/pypi
          index-url = https://nexus.env.liquidvu.com/repository/pypi-all/simple
          keyring-provider = subprocess
        '';
      };

      # ~/.npmrc
      "npmrc" = {
        owner = "iztiev";
        mode = "0600";
        content = ''
          registry=https://nexus.env.liquidvu.com/repository/npm-all/
          always-auth=true
          //nexus.env.liquidvu.com/repository/npm-all/:_auth=${config.sops.placeholder.nexus-auth}
        '';
      };
    };
  };
}
