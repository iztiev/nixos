{ config, lib, ... }:

with lib;

{
  # For machines that must stay up (desktop, servers): no suspend, no hibernate,
  # whatever asks for it (idle timers, the power menu, the sleep key). The screen
  # still turns off when idle; only system sleep is blocked.
  # Under COSMIC, home-manager/cosmic/idle.nix also turns off its idle suspend.
  options.services.never-sleep.enable = mkEnableOption "blocking every kind of system sleep";

  config = mkIf config.services.never-sleep.enable {
    # logind and systemd-sleep refuse every sleep mode; desktops see
    # CanSuspend = "na" and hide or disable their suspend actions.
    systemd.sleep.settings.Sleep = {
      AllowSuspend = "no";
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };

    # And mask the targets, in case anything starts them directly.
    systemd.targets = {
      sleep.enable = false;
      suspend.enable = false;
      hibernate.enable = false;
      hybrid-sleep.enable = false;
      suspend-then-hibernate.enable = false;
    };
  };
}
