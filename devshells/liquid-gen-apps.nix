# liquid-gen-apps:  develop liquid-gen-apps  (= nix develop ~/nixos#liquid-gen-apps)
#
# The tooling its rules (webdb/RULES.md) ask for: Python 3.14 with jinja2 for
# the render script and the host tests, uv/uvx for the linters, and rootless
# Docker with Compose for the container tests. Docker, not Podman: the
# rendered configs rely on Docker's embedded DNS (nginx's resolver 127.0.0.11,
# pg_hba entries by container name), as on the platform they deploy to.
#
# Elsewhere `docker` is Podman (services.podman-custom). In here it is the real
# Docker CLI, talking to this user's rootless Docker daemon (roles.developer),
# which entering the shell starts; it keeps running afterwards, until
# `systemctl --user stop docker` or logout. Start claude in here too, so its
# commands get the same `docker`.
{ pkgs }:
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
    if ! systemctl --user is-active --quiet docker.service; then
      echo "Starting rootless Docker (systemctl --user stop docker to stop it)..."
      systemctl --user start docker.service || echo "Docker didn't start: journalctl --user -u docker" >&2
    fi
  '';
}
