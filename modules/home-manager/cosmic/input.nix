{ lib, osConfig, ... }:

lib.mkIf osConfig.services.cosmic.enable {
  # ── Keyboard ──
  # Same as KDE (kde/plasma.nix): US + Russian, Alt+Shift to switch.
  # xkb_config is written as a whole, so every field must be given; the others
  # are COSMIC's own defaults (XkbConfig::default() in cosmic-comp-config).
  wayland.desktopManager.cosmic.compositor.xkb_config = {
    rules = "";
    model = "";
    layout = "us,ru";
    variant = "";
    options = {
      __type = "optional";
      value = "grp:alt_shift_toggle";
    };
    repeat_delay = 600;
    repeat_rate = 25;
  };

  # Setting any compositor option makes cosmic-manager also write its own
  # default descale_xwayland = false, which would quietly change COSMIC's
  # default. COSMIC 1.12's XwaylandDescaling defaults to Fractional, so pin that.
  wayland.desktopManager.cosmic.compositor.descale_xwayland = {
    __type = "enum";
    variant = "fractional";
  };
}
