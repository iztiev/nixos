# gaia: MacBook Pro 16" 2019 (MacBookPro16,1: i9-9980HK, 32 GB, Apple T2),
# headless container server (rootless Podman). No GUI at all (no
# roles.desktop), lid closed, wired Ethernet through a USB-C adapter.
#
# Disk: NixOS only, macOS removed (disko.nix).
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.nixos-hardware.nixosModules.apple-t2
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "gaia";

  # ── T2 support (nixos-hardware apple-t2) ──
  # t2linux kernel: keyboard, trackpad, NVMe, fans, battery behind the T2.
  # Built from nixpkgs-stable instead of the system's nixpkgs: that exact build
  # is in the t2linux binary cache (below), so it's downloaded, not compiled
  # (checked 2026-12-18). With the system's nixpkgs every nixpkgs update would
  # recompile it here (~1 hour).
  boot.kernelPackages = lib.mkForce (
    let spkgs = inputs.nixpkgs-stable.legacyPackages.x86_64-linux; in
    spkgs.linuxPackagesFor (spkgs.callPackage "${inputs.nixos-hardware}/apple/t2/pkgs/linux-t2" { })
  );
  nix.settings.extra-substituters = [ "https://cache.soopy.moe" ];
  nix.settings.extra-trusted-public-keys = [
    "cache.soopy.moe-1:0RZVsQeR+GOh0VQI9rvnHz55nVXkFardDqfm4+afjPo="
  ];

  # Intel iGPU only (apple-gmux switches the panel to it at boot). The AMD
  # Radeon 5500M stays driven by amdgpu, which powers it down when idle.
  hardware.apple-t2.enableIGPU = true;
  # Wi-Fi/Bluetooth firmware (downloaded from a macOS recovery image): not
  # needed, gaia is on Ethernet.
  hardware.apple-t2.firmware.enable = false;
  hardware.enableRedistributableFirmware = true;   # i915 GuC/HuC, amdgpu

  # ── Boot ──
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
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
  # Always on the charger: hold the battery at 80% (the t2linux kernel's
  # charge limiter). Check: cat /sys/class/power_supply/*/charge_control_end_threshold
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{type}=="Battery", ATTR{charge_control_end_threshold}="80"
  '';

  # ── Network ──
  # Static, as under Ubuntu: 192.168.100.100 behind the 192.168.100.1 router.
  # Any wired interface (the USB-C adapter's name follows its MAC address).
  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.networks."10-wired" = {
    matchConfig.Name = "en*";
    address = [ "192.168.100.100/24" ];
    gateway = [ "192.168.100.1" ];
    dns = [ "192.168.100.1" "1.1.1.1" ];
    linkConfig.RequiredForOnline = "routable";
  };

  # ── Containers ──
  # Rootless Podman, as iztiev (modules/nixos/services/podman.nix). Linger
  # starts iztiev's user services at boot instead of at first login, among
  # them podman-restart, which brings back containers with restart: always /
  # unless-stopped. Published ports go through the NixOS firewall (rootless
  # containers don't bypass it): open them in networking.firewall.allowedTCPPorts.
  services.podman-custom.enable = true;
  users.users.iztiev.linger = true;

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): gaia.ts.iztiev.dev ──
  # A server: reaches the other servers, and iztiev's machines reach it
  services.tailnet = {
    enable = true;
    tags = [ "tag:server" ];
  };

  system.stateVersion = "27.05";
}
