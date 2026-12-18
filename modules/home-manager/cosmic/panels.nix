{ config, lib, osConfig, ... }:

let
  cfg = config.development;

  # The KDE task-manager launchers (kde/panels.nix), with the COSMIC file
  # manager and terminal standing in for Dolphin and Konsole.
  baseFavorites = [
    "com.system76.CosmicFiles"
    "com.system76.CosmicTerm"
    "firefox"
    "chromium-browser"
  ];

  editorFavorites = lib.optional cfg.zed.enable "dev.zed.Zed";
in

lib.mkIf osConfig.services.cosmic.enable {
  # ── COSMIC Panel ──
  # KDE layout: a single bottom panel on every screen, and nothing else. Listing
  # only this entry replaces both COSMIC defaults, the top "Panel" and the
  # bottom "Dock".
  wayland.desktopManager.cosmic.panels = [
    {
      name = "Panel";
      anchor = { __type = "enum"; variant = "Bottom"; };
      # Both monitors (KDE: screen = [ 0 1 ]).
      output = { __type = "enum"; variant = "All"; };
      expand_to_edges = true;
      # Floating, like the KDE panel: held off the screen edge by a small gap.
      anchor_gap = true;
      margin = 4;
      # Square corners. Unset, the radius follows the theme's roundness.
      border_radius_override = { __type = "optional"; value = 0; };
      autohide = { __type = "optional"; value = null; };
      background = { __type = "enum"; variant = "ThemeDefault"; };
      opacity = 1.0;
      # 48 px: ~86% of the "M" preset (56 px). Custom(n) scales icons and
      # padding to exactly n px; the next preset down, "S", is 40 px.
      size = { __type = "raw"; value = "Custom(48)"; };
      plugins_center = { __type = "optional"; value = null; };
      plugins_wings = {
        __type = "optional";
        value = {
          __type = "tuple";
          value = [
            # Left: app menu, workspace numbers (current one highlighted,
            # click to switch), then the task manager (KDE: kickoff, iconTasks).
            [
              "com.system76.CosmicPanelAppButton"
              "com.system76.CosmicAppletWorkspaces"
              "com.system76.CosmicAppList"
            ]
            # Right: the tray, with the clock at the far edge (KDE: systemTray,
            # digitalClock). Battery (with the power profiles) only on laptops
            # (roles.laptop). COSMIC has no
            # "show desktop" applet, so KDE's showdesktop has no counterpart.
            # Tiling: toggles stacked (floating) / tiled windows per workspace.
            ([
              "com.system76.CosmicAppletTiling"
              "com.system76.CosmicAppletInputSources"
              "com.system76.CosmicAppletStatusArea"
              "com.system76.CosmicAppletAudio"
              "com.system76.CosmicAppletNetwork"
              "com.system76.CosmicAppletBluetooth"
              "com.system76.CosmicAppletNotifications"
            ]
            ++ lib.optional osConfig.roles.laptop.enable "com.system76.CosmicAppletBattery"
            ++ [
              "com.system76.CosmicAppletPower"
              "com.system76.CosmicAppletTime"
            ])
          ];
        };
      };
    }
  ];

  # Task manager: pinned launchers, showing only the windows on the panel's own
  # screen (KDE: showTasks.onlyInCurrentScreen = true).
  # The App Library button shows an icon only on panels sized S/M/L/XL; with
  # Custom(48) above it falls back to the text "Applications". Force the icon.
  # Keyed by panel name; only "Panel" exists here.
  wayland.desktopManager.cosmic.configFile."com.system76.CosmicPanelButton" = {
    version = 1;
    entries.configs = {
      __type = "map";
      value = [
        {
          key = "Panel";
          value.force_presentation = {
            __type = "optional";
            value = { __type = "enum"; variant = "Icon"; };
          };
        }
      ];
    };
  };

  wayland.desktopManager.cosmic.applets.app-list.settings = {
    favorites = baseFavorites ++ editorFavorites;
    filter_top_levels = {
      __type = "optional";
      value = { __type = "enum"; variant = "ConfiguredOutput"; };
    };
  };
}
