# freya: Hetzner Cloud x86 server, Seafile Pro (modules/nixos/services/
# seafile-server.nix), its files in Hetzner Object Storage (HEL1). Not public:
# xraya's Caddy forwards the Seafile site to it over the private network
# (web-front.nix). Headless and minimal (roles.minimal).
#
# Install (wipes the disk; from a workstation, freya booted into Hetzner's
# Rescue or Ubuntu with the id_hetzner key; see docs/hetzner-servers.md):
#   ./scripts/install.sh freya
# Rebuild from a workstation:
#   ./scripts/rebuild.sh freya
{ ... }:
let
  privateIp = "10.0.0.3";   # Hetzner private network, as set in the Cloud Console
in
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "freya";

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
  # Public: IPv4 by DHCP (157.180.123.29), for SSH, updates and S3; no site is served
  # on it. IPv6: Hetzner's /64, set statically.
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "enp1s0";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f9:c013:6b92::1/64" ];
    gateway = [ "fe80::1" ];
    linkConfig.RequiredForOnline = "routable";
  };
  # Hetzner private network 10.0.0.0/16 (freya: 10.0.0.3), by DHCP. Seafile is published on it,
  # so it must be up before the containers start.
  systemd.network.networks."20-private" = {
    matchConfig.Name = "enp7s0";
    networkConfig.DHCP = "ipv4";
    linkConfig.RequiredForOnline = "routable";
  };

  # Only what the services need: no Home Manager, dev tools, docs, fonts
  roles.minimal.enable = true;

  # ── Seafile ──
  # Reached only by xraya's Caddy (services.web-front.seafileUpstream there).
  services.seafile-server = {
    enable = true;
    listenAddress = privateIp;
    backup = true;   # databases and config: nightly to the Storage Box
    # Hetzner Object Storage, Helsinki (S3 key: seafile-s3-* in secrets/hosts/freya.yaml)
    s3 = {
      host = "hel1.your-objectstorage.com";
      region = "hel1";
      buckets = {
        commit = "iztiev-seafile-commit";
        fs = "iztiev-seafile-fs";
        block = "iztiev-seafile-blocks";
      };
    };
  };

  # ── Backups ──
  # Nightly restic to the Storage Box, as sub-account u756726-sub2 (base
  # directory freya/). What: services.seafile-server.backup above.
  services.backup-custom = {
    enable = true;
    user = "u756726-sub2";
  };

  system.stateVersion = "27.05";
}
