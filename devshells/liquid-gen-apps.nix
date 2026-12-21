# liquid-gen-apps:  develop liquid-gen-apps  (= nix develop ~/nixos#liquid-gen-apps)
#
# The tooling its rules (webdb/RULES.md) ask for: Python 3.14 with jinja2 for
# the render script and the host tests, uv/uvx for the linters, and rootless
# Docker with Compose for the container tests. Docker, not Podman: the
# rendered configs rely on Docker's embedded DNS (nginx's resolver 127.0.0.11,
# pg_hba entries by container name), as on the platform they deploy to.
#
# Docker comes only with this shell, nothing is installed system-wide:
# entering it starts this user's rootless Docker daemon as a transient user
# service (docker-rootless), with what rootless Podman already needs from the
# system (newuidmap, subordinate UIDs). There is one daemon per user, shared
# by every shell and agent using Docker: it keeps running after the shell
# exits, until `systemctl --user stop docker-rootless`, logout or (with
# lingering, as on gaia) a reboot. Stopping it ends everyone's containers:
# check `docker ps` first. Images and containers are in ~/.local/share/docker,
# apart from Podman's.
#
# Elsewhere `docker` is Podman (services.podman-custom); in here it's Docker,
# and DOCKER_HOST points at Docker's socket. Start claude in here too, so its
# commands get the same `docker`.
{ pkgs }:
let
  daemonPath = pkgs.lib.makeBinPath (with pkgs; [ docker rootlesskit slirp4netns iptables ]);
in
pkgs.mkShell {
  name = "liquid-gen-apps";

  packages = with pkgs; [
    (python314.withPackages (ps: [ ps.jinja2 ]))
    uv
    docker          # CLI with the compose and buildx plugins
    docker-compose  # also as `docker-compose`
    curl
    openssl
  ];

  shellHook = ''
    export DOCKER_HOST="unix://$XDG_RUNTIME_DIR/docker.sock"
    if ! systemctl --user is-active --quiet docker-rootless.service; then
      echo "Starting rootless Docker (shared by all your shells; stop: systemctl --user stop docker-rootless)..."
      # Type=notify: returns once the daemon is ready
      systemd-run --user --quiet --collect --unit=docker-rootless \
        -p Type=notify -p NotifyAccess=all -p Delegate=yes -p KillMode=mixed \
        --setenv=PATH="/run/wrappers/bin:${daemonPath}:/run/current-system/sw/bin" \
        ${pkgs.docker}/bin/dockerd-rootless \
        || echo "Docker didn't start: journalctl --user -u docker-rootless" >&2
    fi
  '';
}
