{ lib, osConfig, ... }:

# COSMIC suspends on its own after 30 min idle on AC (15 on battery). On hosts
# that must never sleep (services.never-sleep, modules/nixos/hardware/never-sleep.nix)
# turn that off too, instead of letting it call a suspend that systemd refuses.
# Only the suspend timers are written; screen-off keeps COSMIC's default.
lib.mkIf (osConfig.services.cosmic.enable && osConfig.services.never-sleep.enable) {
  wayland.desktopManager.cosmic.idle = {
    suspend_on_ac_time = { __type = "optional"; value = null; };
    suspend_on_battery_time = { __type = "optional"; value = null; };
  };
}
