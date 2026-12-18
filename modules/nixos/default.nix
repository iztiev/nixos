{ ... }: {
  imports = [
    ./nvidia.nix
    ./kde.nix
    ./cosmic.nix
    ./secure-boot.nix
    ./sops.nix
    ./steam.nix
    ./printer-scanner.nix
    ./docker.nix
    ./woeusb.nix
    ./xray.nix
    ./never-sleep.nix
    ./roles/common.nix
    ./roles/desktop.nix
  ];
}
