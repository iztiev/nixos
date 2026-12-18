{ ... }: {
  imports = [
    ./nvidia.nix
    ./secure-boot.nix
    ./printer-scanner.nix
    ./never-sleep.nix
  ];
}
