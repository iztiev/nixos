{ lib, osConfig, ... }:

let
  # Round windows, nearly square buttons. COSMIC picks a corner level per
  # element (libcosmic theme/style/button.rs, cosmic-comp shell/element/window.rs):
  #   radius_s   window corners (compositor and app windows), plus menus, menu
  #              items, text inputs and sidebar items
  #   radius_xl  buttons: standard, suggested, destructive, text, icon, header bar
  #   radius_m   vertical icon buttons, dropdowns
  #   radius_l   large containers
  #   radius_xs  small details (cards, table rows, active links)
  # Windows keep COSMIC's default (8), buttons and the like get 4, small bits 2.
  # Settings → Appearance → Style shows this as "Square" (it looks at radius_m).
  radius = r: { __type = "tuple"; value = [ r r r r ]; };
  corners = {
    radius_0 = radius 0.0;
    radius_xs = radius 2.0;
    radius_s = radius 8.0;
    radius_m = radius 4.0;
    radius_l = radius 4.0;
    radius_xl = radius 4.0;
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
  # ── Style: round windows, nearly square buttons ──
  # The panel has its own override in panels.nix (0, fully square).
  wayland.desktopManager.cosmic.configFile = lib.genAttrs themeComponents (_: {
    version = 2;
    entries.corner_radii = corners;
  });
}
