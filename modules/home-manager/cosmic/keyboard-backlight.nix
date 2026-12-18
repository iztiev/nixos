{ lib, pkgs, osConfig, ... }:

# Laptop keyboard backlight key. On thea (Zenbook A16) F4 sends the toggle key
# XF86KbdLightOnOff (KEY_KBDILLUMTOGGLE), and COSMIC only handles brightness
# up/down keys. This steps through the levels instead: off, 1, 2, 3, off...
# Through UPower, like COSMIC itself, so no root needed.
let
  cycle = pkgs.writeShellScript "keyboard-backlight-cycle" ''
    call() {
      ${pkgs.systemd}/bin/busctl call org.freedesktop.UPower \
        /org/freedesktop/UPower/KbdBacklight org.freedesktop.UPower.KbdBacklight "$@"
    }
    max=$(call GetMaxBrightness | cut -d' ' -f2)
    now=$(call GetBrightness | cut -d' ' -f2)
    call SetBrightness i $(( (now + 1) % (max + 1) ))
  '';
in
lib.mkIf (osConfig.services.cosmic.enable && osConfig.roles.laptop.enable) {
  # Custom shortcuts: declaring any replaces those added in COSMIC Settings.
  wayland.desktopManager.cosmic.shortcuts = [
    {
      description = { __type = "optional"; value = "Keyboard backlight"; };
      key = "XF86KbdLightOnOff";
      action = { __type = "enum"; variant = "Spawn"; value = [ "${cycle}" ]; };
    }
  ];
}
