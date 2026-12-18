# thea: ASUS Zenbook A16 (UX3607OA), Snapdragon X2 Elite Extreme, aarch64.
# NixOS only: Windows is removed (1 TB is too little to split usefully).
#
# Not installed yet. install.sh generates hardware-configuration.nix and puts
# thea's host key into .sops.yaml.
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.glymur-flake.nixosModules.default      # A16 kernel, device tree, firmware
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

  # ── Hardware support: burk3/glymur-flake ──
  # The standard kernel can't light the built-in panel (eDP link training
  # fails) and lacks Wi-Fi power sequencing, battery, EC, audio and camera
  # patches (first boots, 2026-12-18). The flake's module brings a patched
  # kernel, the device tree (with its overlays), boot options, early-boot
  # drivers, and the ASUS firmware (DSPs, Wi-Fi board file, Bluetooth,
  # speaker topology), fetched from ASUS's public driver package.
  # Options: hardware.asus-zenbook-a16.* (see the flake's README).
  #
  # Kernel built with the flake's own pinned nixpkgs, not the system's: a
  # system update then doesn't recompile it. It compiles on thea (no binary
  # cache), only when the glymur-flake pin in flake.nix changes.
  hardware.asus-zenbook-a16.kernel.pkgs =
    inputs.glymur-flake.inputs.nixpkgs.legacyPackages.aarch64-linux;

  # Secure Boot stays off: Lanzaboote can't load a device tree yet, and the
  # devicetree line systemd-boot uses isn't signature-checked anyway.
  # (boot.secure-boot.enable is off by default.)

  # If boot fails in the initrd, open a root shell there instead of a locked
  # emergency mode: no root password is set. No disk encryption here, and the
  # boot menu editor is on anyway, so this adds no real exposure.
  boot.initrd.systemd.emergencyAccess = true;

  # hardware-configuration.nix is generated at install from the Omarchy live
  # kernel's drivers; one this kernel lacks (or has built in under another
  # name) must not stop the initrd from building.
  boot.initrd.allowMissingModules = true;

  # linux-firmware for the generic Glymur blobs (GPU, Wi-Fi); the module adds
  # the ASUS-specific ones.
  hardware.enableRedistributableFirmware = true;

  # ── Docker ──
  # Rootless, like rhea, but no GPU access (useNvidiaGpu): no NVIDIA here.
  # Images must be arm64 (or multi-arch); amd64-only images won't run.
  services.docker-custom.enable = true;

  system.stateVersion = "27.05";
}
