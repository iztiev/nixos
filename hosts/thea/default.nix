# thea: ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme, aarch64.
# NixOS only: Windows is removed (1 TB is too little to split usefully).
#
# SKELETON: not installed yet. Before installing, from the Omarchy live session:
#   - save `lsmod` and /proc/cmdline (the ASUS firmware is already in the
#     private glymur-firmware repo)
#   - set the disk in disko.nix, replace hardware-configuration.nix
#   - compare /proc/cmdline with boot.kernelParams below
#   - sops: thea's host key into .sops.yaml (see the thea rule there), then
#     `sops updatekeys` on common, workstation and hosts/thea. Its VLESS
#     identity is already in secrets/hosts/thea.yaml.
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.glymur-firmware.nixosModules.default   # ASUS DSP firmware (see Firmware)
  ];

  nixpkgs.hostPlatform = "aarch64-linux";
  networking.hostName = "thea";

  roles.desktop.enable = true;

  # Home Manager parts that only fit thea: its screen at 125%.
  home-manager.users.iztiev.imports = [
    ./home/cosmic-displays.nix
  ];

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

  # Secure Boot stays off: Lanzaboote can't load a device tree yet, and the
  # devicetree line systemd-boot uses isn't signature-checked anyway.
  # (boot.secure-boot.enable is off by default.)

  # Starting point from X1-era Snapdragon laptops. Compare with Omarchy's
  # /proc/cmdline on this machine before trusting them.
  # boot.kernelParams = [ "clk_ignore_unused" "pd_ignore_unused" "systemd.tpm2_wait=0" ];

  # ── Firmware ──
  # linux-firmware has the generic Glymur blobs. The ASUS-signed ADSP and CDSP
  # firmware (qcom/glymur/ASUSTeK/UX3607OA/) only came with Windows; the private
  # glymur-firmware input (imported above) adds it. Without it: no audio, and
  # possibly no battery/charging status. The device tree's soccp.mbn isn't
  # needed: the boot firmware starts the SOCCP and Linux only attaches to it.
  hardware.enableRedistributableFirmware = true;

  # ── Docker ──
  # Rootless, like rhea, but no GPU access (useNvidiaGpu): no NVIDIA here.
  # Images must be arm64 (or multi-arch); amd64-only images won't run.
  services.docker-custom.enable = true;

  system.stateVersion = "27.05";
}
