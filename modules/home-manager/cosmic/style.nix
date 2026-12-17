{ lib, osConfig, ... }:

let
  # COSMIC's "Square" style (Settings → Appearance → Style), copied from
  # Roundness::Square in cosmic-theme: 0 for the zero radius and 2 px for
  # everything else. Matching it exactly makes Settings show "Square" as selected.
  radius = r: { __type = "tuple"; value = [ r r r r ]; };
  square = {
    radius_0 = radius 0.0;
    radius_xs = radius 2.0;
    radius_s = radius 2.0;
    radius_m = radius 2.0;
    radius_l = radius 2.0;
    radius_xl = radius 2.0;
  };

  # Settings writes corner_radii to both the theme and its builder, so do the
  # same, for dark and light. Only this key is written: cosmic-manager's
  # appearance.theme would also run `cosmic-ctl build-theme`, regenerating the
  # whole theme with a tool older than COSMIC 1.12's theme format.
  themeComponents = [
    "com.system76.CosmicTheme.Dark"
    "com.system76.CosmicTheme.Dark.Builder"
    "com.system76.CosmicTheme.Light"
    "com.system76.CosmicTheme.Light.Builder"
  ];
in

lib.mkIf osConfig.services.cosmic.enable {
  # ── Style: square ──
  # Buttons, menus, popups, window corners. The panel has its own override in
  # panels.nix, since the panel would otherwise keep the 2 px radius.
  wayland.desktopManager.cosmic.configFile = lib.genAttrs themeComponents (_: {
    version = 2;
    entries.corner_radii = square;
  });
}
