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

  # ── Mouse ──
  # No pointer acceleration (KDE: accelerationProfile = "none" on the G304)
  # and natural scrolling.
  # input_default applies to every mouse; touchpads use input_touchpad.
  # COSMIC requires `state` in this struct, so it is given explicitly.
  wayland.desktopManager.cosmic.compositor.input_default = {
    state = { __type = "enum"; variant = "Enabled"; };
    acceleration = {
      __type = "optional";
      value = {
        profile = {
          __type = "optional";
          value = { __type = "enum"; variant = "Flat"; };
        };
        speed = 0.0;
      };
    };

    # Natural scrolling, as in KDE (naturalScroll = true). COSMIC's ScrollConfig
    # needs `method` present (custom deserializer), so every field is spelled out;
    # None = libinput default.
    scroll_config = {
      __type = "optional";
      value = {
        natural_scroll = { __type = "optional"; value = true; };
        method = { __type = "optional"; value = null; };
        scroll_button = { __type = "optional"; value = null; };
        scroll_factor = { __type = "optional"; value = null; };
      };
    };
  };

  # Setting any compositor option makes cosmic-manager also write its own
  # default descale_xwayland = false, which would quietly change COSMIC's
  # default. COSMIC 1.12's XwaylandDescaling defaults to Fractional, so pin that.
  wayland.desktopManager.cosmic.compositor.descale_xwayland = {
    __type = "enum";
    variant = "fractional";
  };
}
