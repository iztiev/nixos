# hestia: Hetzner Cloud x86 server (Helsinki) for web apps: Kavita for now
# (modules/nixos/services/kavita-server.nix), later e.g. the iztiev.dev home
# page or an RSS reader. Not public: xraya's Caddy forwards its sites to it
# over the private network (hosts/xraya/default.nix). Headless and minimal
# (roles.minimal).
#
# Install (wipes the disk; from a workstation, hestia booted into Hetzner's
# Rescue or Ubuntu with the id_hetzner key; see docs/hetzner-servers.md):
#   ./scripts/install.sh hestia
# Rebuild from a workstation:
#   ./scripts/rebuild.sh hestia
{ ... }:
let
  privateIp = "10.0.0.5";   # Hetzner private network, as set in the Cloud Console
in
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "hestia";

  # ── Boot ──
  # Hetzner Cloud x86 boots with legacy BIOS: GRUB in the BIOS boot partition
  # (disko.nix fills in boot.loader.grub.devices). The ESP is there too, so
  # the same disk also boots under UEFI.
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
  };

  # ── Network ──
  # Values from the Cloud Console, or on the server from Hetzner's metadata:
  #   curl -s http://169.254.169.254/hetzner/v1/metadata/network-config
  networking.useDHCP = false;
  networking.useNetworkd = true;
  # Public: IPv4 by DHCP (5.222.193.162), for SSH and updates; no site is served on it.
  # IPv6: Hetzner's /64, set statically.
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "enp1s0";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f9:c018:7ac2::1/64" ];
    gateway = [ "fe80::1" ];
    linkConfig.RequiredForOnline = "routable";
  };
  # Hetzner private network 10.0.0.0/16 (hestia: 10.0.0.5), by DHCP. The apps are published on
  # it, so it must be up before they start.
  systemd.network.networks."20-private" = {
    matchConfig.Name = "enp7s0";
    networkConfig.DHCP = "ipv4";
    linkConfig.RequiredForOnline = "routable";
  };

  # Only what the services need: no Home Manager, dev tools, docs, fonts
  roles.minimal.enable = true;

  # ── Kavita ──
  # Books from the Seafile library "Books"; reached only by xraya's Caddy
  # (books.iztiev.dev). The admin, iztiev, is created from the secrets.
  services.kavita-server = {
    enable = true;
    listenAddress = privateIp;
    adminUser = "iztiev";
    hyphenate = "ru";   # word breaks in Russian text (every book)
    backup = true;   # the database: nightly to the Storage Box, restored on reinstall
  };

  # ── Backups ──
  # Nightly restic to the Storage Box, as sub-account u756726-sub3 (base
  # directory hestia/). What: services.kavita-server.backup above.
  services.backup-custom = {
    enable = true;
    user = "u756726-sub3";
  };

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): hestia.ts.iztiev.dev ──
  # A server: reaches the other servers, and iztiev's machines reach it.
  services.tailnet = {
    enable = true;
    tags = [ "tag:server" ];
  };

  system.stateVersion = "27.05";
}
