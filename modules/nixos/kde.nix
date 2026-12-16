{ config, pkgs, lib, ... }:

with lib;

{
  options.services.kde = {
    enable = mkEnableOption "KDE Plasma 6 desktop environment";

    autoLogin = {
      enable = mkEnableOption "automatic login";
      user = mkOption {
        type = types.str;
        default = "";
        description = "User to automatically log in";
      };
    };

    excludePackages = mkOption {
      type = types.listOf types.package;
      default = with pkgs.kdePackages; [
        elisa    # Music player
        kwrited  # Wall message daemon
        discover # KDE Discover (includes Flatpak/Flathub backend)
      ];
      description = "KDE packages to exclude from the default installation";
    };

    extraPackages = mkOption {
      type = types.listOf types.package;
      default = with pkgs.kdePackages; [
        partitionmanager # KDE Partition Manager
        kcalc
        dragon
      ];
      description = "Additional KDE packages to install";
    };

    scaling = {
      qtScaleFactor = mkOption {
        type = types.str;
        default = "1";
        description = "Qt scale factor (1 = 100%, 1.25 = 125%, 1.5 = 150%)";
      };

      gdkScale = mkOption {
        type = types.str;
        default = "1";
        description = "GTK apps scaling (integer only)";
      };

      gdkDpiScale = mkOption {
        type = types.str;
        default = "1";
        description = "GTK DPI scaling (fine-tune)";
      };
    };
  };

  config = mkIf config.services.kde.enable {
    # ── Desktop Environment: KDE Plasma 6 ──
    services.desktopManager.plasma6.enable = true;

    # ── Display Manager: Plasma Login Manager ──
    services.displayManager.plasma-login-manager.enable = true;

    # ── Auto-login ──
    services.displayManager.autoLogin = mkIf config.services.kde.autoLogin.enable {
      enable = true;
      user = config.services.kde.autoLogin.user;
    };

    # ── Exclude unwanted default KDE packages ──
    environment.plasma6.excludePackages = config.services.kde.excludePackages;

    # ── KDE packages ──
    environment.systemPackages = config.services.kde.extraPackages;

    # ── XDG portal (file pickers, screen sharing) ──
    xdg.portal = {
      enable = true;
      extraPortals = [ pkgs.kdePackages.xdg-desktop-portal-kde ];
    };

    # ── Workaround: disable NVIDIA DRM color pipeline (KWin-only crash) ──
    # KWin 6.6.5 segfaults in DrmAbstractColorOp::matchPipeline() when a software
    # color op (e.g. "Brightness and Color" dimming) is matched onto a plane that
    # exposes the new DRM color-pipeline properties from nvidia-open >= 610. It
    # dereferences an invalid DrmProperty, crashing the compositor and taking the
    # whole Wayland session (browsers, Electron apps) down. Triggers: dimmed +
    # fullscreen video, and dimmed + idle screen-lock.
    # Upstream: https://bugs.kde.org/show_bug.cgi?id=520842 (fixed in Plasma 6.6.6,
    # due 2026-07-07). Driver-level disable is the KDE devs' recommended workaround;
    # remove once on KWin >= 6.6.6 (or a 6.7.x where it's confirmed fixed).
    boot.extraModprobeConfig = mkIf config.hardware.nvidia.modesetting.enable ''
      options nvidia-drm color_pipeline=0
    '';

    # ── Qt/KDE Scaling (Wayland) ──
    environment.sessionVariables = {
      QT_AUTO_SCREEN_SCALE_FACTOR = "1";  # Enable automatic scaling
      QT_SCALE_FACTOR = config.services.kde.scaling.qtScaleFactor;
      QT_SCREEN_SCALE_FACTORS = config.services.kde.scaling.qtScaleFactor;
      GDK_SCALE = config.services.kde.scaling.gdkScale;
      GDK_DPI_SCALE = config.services.kde.scaling.gdkDpiScale;
    };
  };
}
