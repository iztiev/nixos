{ ... }: {
  imports = [
    ./sops.nix
    ./podman.nix
    ./xray.nix
    ./xray-server.nix
    ./seafile-server.nix
    ./web-front.nix
    ./headscale-server.nix
    ./backup.nix
    ./tailnet.nix
  ];
}
