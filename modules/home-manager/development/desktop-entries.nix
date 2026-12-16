{ config, lib, ... }:

let
  cfg = config.development;
in
{
  # ── Desktop Entries for JetBrains IDEs ──
  # Fix taskbar/dock icons (any desktop) by setting StartupWMClass
  xdg.desktopEntries = lib.mkMerge [
    (lib.mkIf cfg.python.enable {
      pycharm = {
        name = "PyCharm";
        genericName = "Python IDE";
        comment = "Python IDE from JetBrains";
        exec = "pycharm %f";
        icon = "pycharm";
        terminal = false;
        categories = [ "Development" "IDE" ];
        type = "Application";
        startupNotify = true;
        settings = {
          StartupWMClass = "jetbrains-pycharm";
        };
      };
    })

    (lib.mkIf cfg.web.enable {
      webstorm = {
        name = "WebStorm";
        genericName = "JavaScript IDE";
        comment = "JavaScript IDE from JetBrains";
        exec = "webstorm %f";
        icon = "webstorm";
        terminal = false;
        categories = [ "Development" "IDE" ];
        type = "Application";
        startupNotify = true;
        settings = {
          StartupWMClass = "jetbrains-webstorm";
        };
      };
    })

    (lib.mkIf cfg.go.enable {
      goland = {
        name = "GoLand";
        genericName = "Go IDE";
        comment = "Go IDE from JetBrains";
        exec = "goland %f";
        icon = "goland";
        terminal = false;
        categories = [ "Development" "IDE" ];
        type = "Application";
        startupNotify = true;
        settings = {
          StartupWMClass = "jetbrains-goland";
        };
      };
    })
  ];
}
