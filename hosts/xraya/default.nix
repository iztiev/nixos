# xraya: Hetzner Cloud x86 server, the fleet's door to the internet: the xray
# VLESS/REALITY proxy on 443, with the Seafile site (Caddy, forwarding to
# freya) as its cover site, and Caddy serving the public sites (below). See
# README.md.
# Headless and minimal (roles.minimal): no roles.desktop.
#
# Install (wipes the disk; from a workstation, xraya booted into Hetzner's
# Rescue or Ubuntu with the id_hetzner key; see README.md):
#   ./scripts/install.sh xraya
# Afterwards, rebuild from a workstation:
#   ./scripts/rebuild.sh xraya   (proxy clients: ./scripts/xraya.sh)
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
  # Values from the Cloud Console, or on the server from Hetzner's metadata:
  #   curl -s http://169.254.169.254/hetzner/v1/metadata/network-config
  networking.useDHCP = false;
  networking.useNetworkd = true;
  # Public: IPv4 by DHCP (5.222.78.97); IPv6 isn't offered by DHCP or router
  # advertisements, Hetzner assigns a /64 that is set statically. DNS has
  # AAAA records for this address, so it must be here.
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "enp1s0";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f9:c018:c5ed::1/64" ];
    gateway = [ "fe80::1" ];
    linkConfig.RequiredForOnline = "routable";
  };
  # Hetzner private network 10.0.0.0/16 (xraya: 10.0.0.4), by DHCP, with the
  # route to the rest of the network. Not needed to be online.
  systemd.network.networks."20-private" = {
    matchConfig.Name = "enp7s0";
    networkConfig.DHCP = "ipv4";
    linkConfig.RequiredForOnline = "no";
  };

  # Only what the services need: no Home Manager, dev tools, docs, fonts
  roles.minimal.enable = true;

  # ── Services ──
  services.xray-server = {
    enable = true;
    clients = import ./xray-clients.nix;
  };
  # Caddy behind xray (modules/nixos/services/web-front.nix); the Seafile site
  # goes to freya over the private network
  services.web-front = {
    enable = true;
    seafileUpstream = "10.0.0.3:8000";
  };

  # ── Public web front ──
  # xraya is the fleet's door to the web: xray owns 443 and hands every
  # connection that isn't a proxy client (any other domain included) to Caddy
  # on 127.0.0.1:8443 (web-front.nix). So any site pointed here in DNS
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
    # auto_https disable_redirects (web-front.nix): redirect by hand
    "http://iztiev.dev".extraConfig = ''
      redir https://iztiev.dev{uri} permanent
    '';

    # Kavita on hestia (hosts/hestia), over the private network
    "books.iztiev.dev".extraConfig = ''
      reverse_proxy 10.0.0.5:5000
    '';
    "http://books.iztiev.dev".extraConfig = ''
      redir https://books.iztiev.dev{uri} permanent
    '';
  };

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): xraya.ts.iztiev.dev ──
  # A server: reaches the other servers, and iztiev's machines reach it.
  # (Proxy clients can't reach the mesh: xray blocks geoip:private, which
  # covers the mesh's 100.64.0.0/10 and fd7a:115c:a1e0::/48.)
  services.tailnet = {
    enable = true;
    tags = [ "tag:server" ];
  };

  system.stateVersion = "27.05";
}
