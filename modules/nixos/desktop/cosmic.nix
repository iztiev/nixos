{ config, pkgs, lib, ... }:

with lib;

let
  cfg = config.services.cosmic;
in
{
  options.services.cosmic = {
    enable = mkEnableOption "COSMIC desktop environment";

    autoLogin = {
      enable = mkEnableOption "automatic login";
      user = mkOption {
        type = types.str;
        default = "";
        description = "User to automatically log in";
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [{
      assertion = !config.services.kde.enable;
      message = "Enable only one desktop: services.cosmic or services.kde.";
    }];

    # ── Desktop Environment: COSMIC ──
    # Brings its own XDG portal (xdg-desktop-portal-cosmic) and Xwayland.
    services.desktopManager.cosmic.enable = true;

    # The first-login wizard (theme, layout, language...) would fight the
    # declarative config in home-manager/cosmic, so drop it: no autostart entry.
    environment.cosmic.excludePackages = [ pkgs.cosmic-initial-setup ];

    # ── Display Manager: COSMIC Greeter ──
    services.displayManager.cosmic-greeter.enable = true;

    # ── Auto-login ──
    services.displayManager.autoLogin = mkIf cfg.autoLogin.enable {
      enable = true;
      user = cfg.autoLogin.user;
    };
  };
}
