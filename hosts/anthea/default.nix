# anthea: Hetzner Cloud x86 server, the control server of the fleet's mesh VPN:
# Headscale at tailscale.iztiev.dev, with its own relay (DERP) and STUN
# (modules/nixos/services/headscale-server.nix). On its own public IP, not
# behind xraya, so the mesh doesn't depend on xraya.
# Headless and minimal (roles.minimal). Not a member of the tailnet itself.
#
# Install (wipes the disk; from a workstation, anthea booted into Hetzner's
# Rescue or Ubuntu with the id_hetzner key; see docs/hetzner-servers.md):
#   ./scripts/install.sh anthea
# Rebuild from a workstation:
#   ./scripts/rebuild.sh anthea
{ config, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "anthea";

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
  # Public: IPv4 by DHCP (2.29.213.76); IPv6 isn't offered by DHCP or router
  # advertisements, Hetzner assigns a /64 that is set statically. DNS has
  # AAAA records for this address (tailscale.iztiev.dev), so it must be here.
  systemd.network.networks."10-wan" = {
    matchConfig.Name = "enp1s0";
    networkConfig.DHCP = "ipv4";
    address = [ "2a01:4f9:c015:ff0e::1/64" ];
    gateway = [ "fe80::1" ];
    linkConfig.RequiredForOnline = "routable";
  };
  # Hetzner private network 10.0.0.0/16 (anthea: 10.0.0.2), by DHCP. Headscale
  # doesn't use it.
  systemd.network.networks."20-private" = {
    matchConfig.Name = "enp7s0";
    networkConfig.DHCP = "ipv4";
    linkConfig.RequiredForOnline = "no";
  };

  # Only what the services need: no Home Manager, dev tools, docs, fonts
  roles.minimal.enable = true;

  # ── Headscale ──
  # DNS: tailscale.iztiev.dev A (and AAAA) → anthea, before the first start (Let's
  # Encrypt checks it).
  services.headscale-server = {
    enable = true;
    domain = "tailscale.iztiev.dev";
    baseDomain = "ts.iztiev.dev";   # rhea.ts.iztiev.dev, ...
    users = [ "iztiev" ];
    backup = true;   # database: nightly to the Storage Box, restored on reinstall

    # Who may reach whom. Machines are either iztiev's own (rhea, thea:
    # registered as user iztiev) or servers (gaia, xraya: registered with
    # tag:server). Anything not allowed here is blocked.
    policy = {
      tagOwners."tag:server" = [ "iztiev@" ];
      hosts.thea = "100.64.0.5/32";
      hosts.gaia = "100.64.0.7/32";
      acls = [
        # iztiev's own machines reach everything
        { action = "accept"; src = [ "iztiev@" ]; dst = [ "*:*" ]; }
        # servers reach each other, not the workstations
        { action = "accept"; src = [ "tag:server" ]; dst = [ "tag:server:*" ]; }
        # ...except thea's model server (hosts/thea/llm.nix), for agents on
        # gaia (pi: modules/home-manager/ai/pi.nix). rhea, as iztiev's own
        # machine, reaches it through the first rule.
        { action = "accept"; src = [ "gaia" ]; dst = [ "thea:8080" ]; }
      ];
    };
  };

  # ── Backups ──
  # Nightly restic to the Storage Box, as sub-account u756726-sub1 (base
  # directory anthea/). What: the Headscale database (backup = true above).
  services.backup-custom = {
    enable = true;
    user = "u756726-sub1";
  };

  # iztiev runs the headscale CLI without sudo (users list, nodes list,
  # preauthkeys create): the group can use its socket in /run/headscale. That
  # is full admin over the tailnet, fine on a server only iztiev uses.
  users.users.iztiev.extraGroups = [ config.services.headscale.group ];

  system.stateVersion = "27.05";
}
