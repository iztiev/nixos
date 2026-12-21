# Graphical parts (desktops, browsers, GUI apps) only on workstations
# (roles.desktop); servers like gaia get the shell side: ssh, git, CLI tools.
{ lib, osConfig, ... }: {
  imports = [
    ./ai/default.nix
    ./developer.nix
    ./development/default.nix
    ./ssh/default.nix
    ./update/default.nix
    ./secrets-links.nix
  ] ++ lib.optionals osConfig.roles.desktop.enable [
    ./cosmic/default.nix
    ./firefox/default.nix
    ./chromium/default.nix
    ./slack/default.nix
    ./kde/default.nix
  ];
}
