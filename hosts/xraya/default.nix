# xraya: Hetzner Cloud x86 server, the fleet's door to the internet: the xray
# VLESS/REALITY proxy on 443, with Seafile (behind Caddy) as its cover site,
# and Caddy serving the public sites (below). See README.md.
# Headless and minimal (roles.minimal): no roles.desktop.
#
# Install (wipes the disk; from a workstation, xraya booted into Hetzner's
# Rescue or Ubuntu with the id_hetzner key; see README.md):
#   ./deploy-hetzner.sh xraya
# Afterwards, rebuild from a workstation:
#   ./xraya.sh deploy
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

  # ── Public web front ──
  # xraya is the fleet's door to the web: xray owns 443 and hands every
  # connection that isn't a proxy client (any other domain included) to Caddy
  # on 127.0.0.1:8443 (seafile-server.nix). So any site pointed here in DNS
  # is served by adding a virtual host. Certificates: Let's Encrypt HTTP-01
  # on port 80, once the domain's A record points to xraya.
  #
  # iztiev.dev: short links to this repo, e.g.
  #   bash <(curl -fsSL https://iztiev.dev/nixos/install.sh)
  services.caddy.virtualHosts = {
    "iztiev.dev".extraConfig = ''
      redir /nixos/install.sh https://raw.githubusercontent.com/iztiev/nixos/main/install.sh 302
      redir /nixos https://github.com/iztiev/nixos 302
      respond 404
    '';
    # auto_https disable_redirects (seafile-server.nix): redirect by hand
    "http://iztiev.dev".extraConfig = ''
      redir https://iztiev.dev{uri} permanent
    '';
  };

  system.stateVersion = "27.05";
}
