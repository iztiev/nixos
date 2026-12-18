{ ... }: {
  imports = [
    ./ai/default.nix
    ./cosmic/default.nix
    ./development/default.nix
    ./firefox/default.nix
    ./chromium/default.nix
    ./slack/default.nix
    ./kde/default.nix
    ./ssh/default.nix
    ./update/default.nix
    ./secrets-links.nix
  ];
}
