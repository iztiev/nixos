{ config, pkgs, lib, ... }:
{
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

  # Motherboard was replaced — new TPM chip can't load old anchor secret.
  # LUKS is passphrase-based so TPM sealing is not used; disable the failing service.
  systemd.services.systemd-tpm2-setup.enable = false;

  # ── Windows 11 boot entry ──
  # Syncs the full EFI/Microsoft/Boot/ directory from the Windows EFI partition
  # (found on services.windows-vm.disk) into the NixOS ESP. bootmgfw.efi is stored as windows.efi so
  # systemd-boot does not auto-detect it (it only scans for "bootmgfw.efi"),
  # eliminating the duplicate "Windows Boot Manager" entry. BCD and all other
  # support files remain in place so Windows Boot Manager can locate the OS.
  system.activationScripts.windows-efi-sync = {
    text = ''
      # Locate the ESP on the Windows disk by GPT type rather than a hardcoded
      # filesystem UUID, so a Windows reinstall doesn't break the entry.
      WIN_ESP=$(${pkgs.util-linux}/bin/lsblk -nrpo PATH,PARTTYPE "${config.services.windows-vm.disk}" 2>/dev/null \
        | ${pkgs.gawk}/bin/awk 'tolower($2)=="c12a7328-f81f-11d2-ba4b-00a0c93ec93b" {print $1; exit}')
      WIN_MOUNT=$(${pkgs.coreutils}/bin/mktemp -d)
      if [ -n "$WIN_ESP" ] && ${pkgs.util-linux}/bin/mount -t vfat "$WIN_ESP" "$WIN_MOUNT" -o ro,noatime 2>/dev/null; then
        if [ -d "$WIN_MOUNT/EFI/Microsoft/Boot" ]; then
          ${pkgs.coreutils}/bin/mkdir -p /boot/EFI/Microsoft
          ${pkgs.rsync}/bin/rsync -a --delete --exclude='bootmgfw.efi' \
            "$WIN_MOUNT/EFI/Microsoft/Boot/" /boot/EFI/Microsoft/Boot/
          ${pkgs.coreutils}/bin/cp -f \
            "$WIN_MOUNT/EFI/Microsoft/Boot/bootmgfw.efi" \
            /boot/EFI/Microsoft/Boot/windows.efi
        fi
        ${pkgs.util-linux}/bin/umount "$WIN_MOUNT"
      fi
      ${pkgs.coreutils}/bin/rmdir "$WIN_MOUNT"
    '';
    deps = [];
  };

  # Write the loader entry after lanzaboote has managed its own entries.
  # z- prefix sorts it last in the boot menu (after all NixOS generations).
  system.activationScripts.windows-boot-entry = {
    text = ''
      ${pkgs.coreutils}/bin/mkdir -p /boot/loader/entries
      printf 'title   Windows 11\nefi     /EFI/Microsoft/Boot/windows.efi\n' \
        > /boot/loader/entries/z-windows.conf
    '';
    deps = [ "windows-efi-sync" ];
  };
}
