{ config, pkgs, lib, ... }:

with lib;

{
  # Not every machine can use it: T2 Macs only trust Apple/Microsoft keys, and
  # Lanzaboote can't load a DeviceTree (Snapdragon laptops). Those use plain
  # systemd-boot, which is the default when this is off.
  options.boot.secure-boot.enable = mkEnableOption "Secure Boot via Lanzaboote";

  config = mkIf config.boot.secure-boot.enable {
    # ── Secure Boot via Lanzaboote ──
    # Lanzaboote replaces systemd-boot — must force it off
    environment.systemPackages = with pkgs; [
      sbctl
    ];

    boot.loader.systemd-boot.enable = lib.mkForce false;
    # Use maximum available resolution (UHD/4K)
    boot.loader.systemd-boot.consoleMode = "max";
    # Auto-boot after 2 seconds
    # boot.loader.timeout = 2;

    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";

      # Fresh install: keys are created on first boot (generate-sb-keys.service);
      # until then lanzaboote installs unsigned EFI files (allowUnsigned).
      autoGenerateKeys.enable = true;

      # prepare-sb-auto-enroll.service exports PK/KEK/db to /boot/loader/keys/auto
      # and re-signs the ESP; systemd-boot enrolls them on the next boot when the
      # firmware is in Setup Mode. A no-op once keys are enrolled.
      autoEnrollKeys = {
        enable = true;
        autoReboot = true;
        # Default true; stated explicitly because Windows and the NVIDIA GOP
        # option ROM are signed by Microsoft — without these the machine won't POST.
        includeMicrosoftKeys = true;
      };
    };
  };
}
