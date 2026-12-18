{ ... }: {
  imports = [
    ./sops.nix
    ./podman.nix
    ./xray.nix
    ./xray-server.nix
    ./seafile-server.nix
    ./headscale-server.nix
    ./backup.nix
    ./tailnet.nix
  ];
}
