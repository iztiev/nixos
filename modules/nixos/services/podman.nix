{ config, pkgs, lib, ... }:

# Rootless Podman for every user, in place of Docker: no daemon; each user's
# containers live in their own storage (~/.local/share/containers).
#
# Docker compatibility: the `docker` command is Podman, and DOCKER_HOST points
# at the user's Podman socket, so docker-compose, dive, testcontainers and
# editors' dev containers talk to Podman. (Developer machines also have real,
# rootless Docker, roles/developer.nix, used only inside dev shells that ask
# for it; this `docker` takes precedence over its CLI everywhere else.)
#
# Registry logins (`podman login`, `docker login`, `podman compose`) all go to
# ~/.docker/config.json (REGISTRY_AUTH_FILE below): Podman's default file is
# in $XDG_RUNTIME_DIR and is gone after a reboot, and docker-compose only
# reads the Docker file.
#
# Published ports go through the NixOS firewall (rootless containers don't
# bypass it). Ports below 1024 need net.ipv4.ip_unprivileged_port_start.

let
  cfg = config.services.podman-custom;
  podman = config.virtualisation.podman.package;
in
{
  options.services.podman-custom = {
    enable = lib.mkEnableOption "rootless Podman with Docker compatibility";

    useNvidiaGpu = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Give containers the NVIDIA GPU (CDI): `--gpus all` or `--device nvidia.com/gpu=all`.";
    };

    autoPrune = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Weekly, remove each user's unused images, containers and networks (not volumes).";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.podman = {
      enable = true;
      # `docker` runs podman: below, rather than dockerCompat, so that it wins
      # over Docker's own CLI where that is installed too
      dockerCompat = false;
      # Container names resolve on the default network too (compose networks
      # already have DNS).
      defaultNetwork.settings.dns_enabled = true;
    };

    # Short names (`nginx`, `postgres:16`) mean Docker Hub, as in Docker.
    # Fully qualified names (registry.example.com/image) are unaffected.
    # (registries.search was removed with Podman 6's registries.conf v2.)
    virtualisation.containers.registries.settings.unqualified-search-registries = [ "docker.io" ];

    # Container logs go to the (user) journal; journald caps their size.
    # `podman logs` reads them from there.
    virtualisation.containers.containersConf.settings.containers.log_driver = "journald";

    # GPU: the toolkit writes a CDI spec that rootless Podman reads directly.
    hardware.nvidia-container-toolkit.enable = cfg.useNvidiaGpu;

    environment.extraInit = ''
      if [ -n "$XDG_RUNTIME_DIR" ] && [ "$(id -u)" != 0 ]; then
        export DOCKER_HOST="''${DOCKER_HOST:-unix://$XDG_RUNTIME_DIR/podman/podman.sock}"
      fi
      export REGISTRY_AUTH_FILE="''${REGISTRY_AUTH_FILE:-$HOME/.docker/config.json}"
    '';

    environment.systemPackages = with pkgs; [
      (lib.hiPrio (runCommand "podman-docker-compat" { } ''
        mkdir -p $out/bin
        ln -s ${podman}/bin/podman $out/bin/docker
      ''))
      docker-compose # also what `podman compose` / `docker compose` run
      dive           # image layers: dive --source podman <image>
      podman-tui     # container overview (ctop is Docker-only)
    ];

    # No daemon, so nothing restarts containers after a reboot by itself:
    # this user unit (shipped with Podman) starts those with restart policy
    # always / unless-stopped. At login, or at boot for users with linger.
    systemd.user.services.podman-restart.wantedBy = [ "default.target" ];

    # virtualisation.podman.autoPrune only covers root's storage.
    systemd.user.services.podman-prune = lib.mkIf cfg.autoPrune {
      description = "Remove unused Podman images, containers and networks";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${podman}/bin/podman system prune --all --force";
      };
    };
    systemd.user.timers.podman-prune = lib.mkIf cfg.autoPrune {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "weekly";
        Persistent = true;
      };
    };
  };
}
