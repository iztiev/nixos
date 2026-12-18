# thea: ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme, aarch64.
# Dual-boots with Windows, which stays for firmware/BIOS/EC updates.
#
# SKELETON: not installed yet. Before installing, from the Omarchy live session:
#   - compare its /proc/cmdline with boot.kernelParams below
#   - copy /lib/firmware/qcom/glymur/ASUSTeK/UX3607OA/ into a private repo
#     and add it as hardware.firmware (see Firmware below)
#   - replace hardware-configuration.nix with nixos-generate-config's output
#   - sops: thea's host key into .sops.yaml, secrets/hosts/thea.yaml with its
#     VLESS identity, then enable xray below
{ config, pkgs, lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = "thea";

  roles.desktop.enable = true;

  # ── Desktop Environment ──
  services.kde.enable = false;
  services.cosmic.enable = true;

  # ── Boot ──
  # The firmware has only Windows-on-ARM ACPI tables, which Linux can't use, so
  # the bootloader hands the kernel the upstream device tree instead (in the
  # kernel since 7.3; linuxPackages_latest from the desktop role). systemd-boot
  # copies it next to the kernel and adds a `devicetree` line to each entry.
  # After the first build, check /boot/loader/entries for that line.
  hardware.deviceTree = {
    enable = true;
    name = "qcom/glymur-asus-zenbook-a16-ux3607oa.dtb";
  };

  # Windows' EFI partition (~260 MB) is too small for NixOS kernels. systemd-boot
  # itself goes there (/efi), kernels and initrds go on an extra XBOOTLDR
  # partition (/boot) created next to it at install. Windows' files are untouched.
  boot.loader.efi.efiSysMountPoint = "/efi";
  boot.loader.systemd-boot.xbootldrMountPoint = "/boot";

  # Secure Boot stays off: Lanzaboote can't load a device tree yet, and the
  # devicetree line systemd-boot uses isn't signature-checked anyway.
  # (boot.secure-boot.enable is off by default.) BitLocker on Windows must be
  # off or suspended, or the boot changes will trigger recovery.

  # Starting point from X1-era Snapdragon laptops. Compare with Omarchy's
  # /proc/cmdline on this machine before trusting them.
  # boot.kernelParams = [ "clk_ignore_unused" "pd_ignore_unused" "systemd.tpm2_wait=0" ];

  # ── Firmware ──
  # linux-firmware has the generic Glymur blobs. The ASUS-signed DSP firmware
  # (qcadsp8480.mbn, qccdsp8480.mbn in qcom/glymur/ASUSTeK/UX3607OA/) only
  # comes from Windows; it goes in a private flake input, added here as
  #   hardware.firmware = [ inputs.thea-firmware.packages.aarch64-linux.default ];
  # Without it: no audio, and possibly no battery/charging status.
  hardware.enableRedistributableFirmware = true;

  # Windows dual-boot: keep the hardware clock in local time
  time.hardwareClockInLocalTime = true;

  # ── Proxy ──
  # Off until secrets/hosts/thea.yaml holds thea's own VLESS identity
  # (vless-id, vless-email, vless-public-key, vless-short-id).
  services.xray-custom.enable = false;

  system.stateVersion = "27.05";
}
