# xraya: Hetzner Cloud x86 server, takes over anthea's role: the xray
# VLESS/REALITY proxy on 443, with Seafile (behind Caddy) as its cover site.
# Headless and minimal (roles.minimal): no roles.desktop.
#
# Install (wipes the disk; from a workstation, xraya booted into any Linux
# reachable as root, e.g. Hetzner's rescue system):
#   ./deploy-new.sh xraya root@<ip>
# Afterwards, rebuild from a workstation:
#   ./xray-client.sh deploy
{ ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "xraya";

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
  # IPv4 by DHCP. Hetzner gives IPv6 as a /64 that must be set statically;
  # add it when needed (address from the Cloud Console):
  #   address = [ "2a01:4f9:xxxx:xxxx::1/64" ]; gateway = [ "fe80::1" ];
  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "en*";
    networkConfig.DHCP = "ipv4";
    linkConfig.RequiredForOnline = "routable";
  };

  # Only what the services need: no Home Manager, dev tools, docs, fonts
  roles.minimal.enable = true;

  # ── Services ──
  services.xray-server = {
    enable = true;
    clients = import ./xray-clients.nix;
  };
  services.seafile-server.enable = true;

  system.stateVersion = "27.05";
}
