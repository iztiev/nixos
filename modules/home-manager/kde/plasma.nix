{ lib, osConfig, ... }:

lib.mkIf osConfig.services.kde.enable {
  # ── KDE Plasma Configuration ──
  programs.plasma = {
    enable = true;

    workspace = {
      lookAndFeel = "org.kde.breezedark.desktop";
    };

    input = {
      keyboard = {
        layouts = [
          { layout = "us"; }
          { layout = "ru"; }
        ];
        options = [ "grp:alt_shift_toggle" ];
      };

      mice = [
        {
          name = "Logitech G304";
          vendorId = "046d";
          productId = "4074";
          naturalScroll = true;
          accelerationProfile = "none";
        }
      ];
    };

    configFile = {
      # Global KDE settings
      kdeglobals = {
        KScreen = {
          ScaleFactor = 1;
          ScreenScaleFactors = "1";
        };
        General.BrowserApplication = "firefox.desktop";
      };

      # Font DPI settings (96 = 100%)
      kcmfonts.General.forceFontDPI = 96;

      # KWin Wayland settings
      kwinrc = {
        Xwayland.Scale = 1;
        TabBox.MultiScreenMode = 1;
      };

      # Klipper clipboard history
      klipperrc.General.MaxClipItems = 50;

      # Session Management - start with empty session
      ksmserverrc.General = {
        loginMode = "emptySession";
        confirmLogout = false;
      };

      # DD.MM.YYYY date format, 24-hour clock (matches system LC_TIME = de_DE.UTF-8)
      "plasma-localerc".Formats.LC_TIME = "de_DE.UTF-8";
      # 1 234 567,89 number format (matches system LC_NUMERIC = ru_RU.UTF-8)
      "plasma-localerc".Formats.LC_NUMERIC = "ru_RU.UTF-8";
      # A4 paper format (matches system LC_PAPER = de_DE.UTF-8)
      "plasma-localerc".Formats.LC_PAPER = "de_DE.UTF-8";
    };
  };

}
