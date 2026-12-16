{ config, lib, osConfig, ... }:

let
  cfg = config.development;

  baseLaunchers = [
    "applications:org.kde.dolphin.desktop"
    "applications:org.kde.konsole.desktop"
    "applications:firefox.desktop"
    "applications:chromium-browser.desktop"
  ];

  editorLaunchers =
    lib.optional cfg.zed.enable "applications:dev.zed.Zed.desktop";

  panelWidgets = [
    { kickoff = {}; }
    {
      iconTasks = {
        launchers = baseLaunchers ++ editorLaunchers;
        behavior = {
          grouping.method = "none";
          middleClickAction = "close";
          showTasks.onlyInCurrentScreen = true;
        };
      };
    }
    "org.kde.plasma.marginsseparator"
    { systemTray = {}; }
    { digitalClock = {}; }
    "org.kde.plasma.showdesktop"
  ];
in

lib.mkIf osConfig.services.kde.enable {
  # ── KDE Plasma Panels ──
  programs.plasma.panels = [
    {
      location = "bottom";
      height = 44;
      floating = true;
      screen = [ 0 1 ];
      widgets = panelWidgets;
    }
  ];
}
