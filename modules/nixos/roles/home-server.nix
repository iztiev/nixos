# Headless machines at home that stay on: gaia, and thea's "llm" boot entry
# (hosts/thea). No GUI (not with roles.desktop), used over SSH and the tailnet.
# Unlike roles.minimal they keep Home Manager's shell side and nixpkgs, so
# they can be rebuilt on the machine itself.
#
# Networking (Ethernet, Wi-Fi) and the tailnet stay per host: a tailnet tag
# change needs a new key and a re-join (services/tailnet.nix).
{ config, lib, ... }:

with lib;

{
  options.roles.homeServer.enable =
    mkEnableOption "the headless home-server role (always on, lid closed, no GUI)";

  config = mkIf config.roles.homeServer.enable {
    assertions = [{
      assertion = !config.roles.desktop.enable;
      message = "roles.homeServer and roles.desktop are exclusive.";
    }];

    # ── Boot ──
    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.configurationLimit = mkDefault 10;
    boot.loader.efi.canTouchEfiVariables = true;
    # The screen turns off after a minute (it's never looked at).
    boot.kernelParams = [ "consoleblank=60" ];

    # ── Always on ──
    services.never-sleep.enable = true;
    services.logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchExternalPower = "ignore";
      HandleLidSwitchDocked = "ignore";
    };

    # Always on the charger: the CPU's performance governor (top clock,
    # boosting at once) instead of the kernel's default. A host with its own
    # profile switching (thea: system76-power by power source) sets it there.
    powerManagement.cpuFreqGovernor = mkDefault "performance";
  };
}
