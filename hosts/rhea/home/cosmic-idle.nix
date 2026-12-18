{ lib, osConfig, ... }:

# rhea never turns its screen off on idle, and so never locks on its own:
# COSMIC has no separate auto-lock setting, it locks whenever its idle timer
# turns the screen off (cosmic-idle). Manual locking (Super+Escape) still works.
# The suspend timers are in modules/home-manager/cosmic/idle.nix.
lib.mkIf osConfig.services.cosmic.enable {
  wayland.desktopManager.cosmic.idle.screen_off_time = {
    __type = "optional";
    value = null;
  };
}
