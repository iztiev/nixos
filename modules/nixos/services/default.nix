{ ... }: {
  imports = [
    ./sops.nix
    ./docker.nix
    ./xray.nix
    ./xray-server.nix
    ./seafile-server.nix
  ];
}
