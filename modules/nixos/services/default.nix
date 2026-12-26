{ ... }: {
  imports = [
    ./sops.nix
    ./podman.nix
    ./xray.nix
    ./xray-server.nix
    ./seafile-server.nix
    ./seafile-sync.nix
    ./kavita-server.nix
    ./web-front.nix
    ./headscale-server.nix
    ./backup.nix
    ./tailnet.nix
    ./azeroth-server.nix
  ];
}
