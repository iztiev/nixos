# Single-purpose servers (xraya): only what their services need. Nothing is
# built or edited on them: they are deployed from a workstation
# (nixos-rebuild --target-host), so they get no Home Manager (flake.nix), no
# development tools, no docs, no fonts and no copy of nixpkgs.
{ config, lib, ... }:

with lib;

{
  options.roles.minimal.enable =
    mkEnableOption "the minimal server role (no Home Manager, docs, fonts or dev tools)";

  config = mkIf config.roles.minimal.enable {
    # From nixpkgs' profiles/minimal.nix (logrotate kept: the services log)
    documentation.enable = false;
    documentation.doc.enable = false;
    documentation.info.enable = false;
    documentation.man.enable = false;
    documentation.nixos.enable = false;
    environment.defaultPackages = [ ];   # perl, rsync, strace
    environment.stub-ld.enable = false;
    programs.command-not-found.enable = false;
    services.udisks2.enable = false;
    xdg.autostart.enable = false;
    xdg.icons.enable = false;
    xdg.mime.enable = false;
    xdg.sounds.enable = false;

    # No fontconfig: drops the fonts other modules add (Izosevka)
    fonts.fontconfig.enable = false;

    # No nixpkgs source in the flake registry and NIX_PATH (~200 MiB): nothing
    # here evaluates Nix, builds happen on the workstation that deploys
    nixpkgs.flake.setFlakeRegistry = false;
    nixpkgs.flake.setNixPath = false;
  };
}
