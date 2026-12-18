# The fleet's mesh VPN, client side: the stock Tailscale client, logged into
# our Headscale (tailscale.iztiev.dev on anthea, headscale-server.nix) instead of
# Tailscale's servers. Machines reach each other directly where NAT allows,
# else through anthea's relay over HTTPS 443.
#
# Names: <host>.ts.iztiev.dev (MagicDNS, only inside the mesh; the short name
# works too). Who may reach whom is anthea's policy (hosts/anthea): iztiev's
# own machines reach everything, servers (tags = [ "tag:server" ]) only reach
# each other. The firewall trusts the tailscale0 interface: the policy is the
# gate.
#
# Joining: a single-use pre-auth key in secrets/hosts/<host>.yaml
# (tailscale-auth-key), used once when the machine isn't logged in yet (first
# boot, or after a reinstall). Made by ./hetzner/anthea.sh key <host>, which
# also removes the old registration of a reinstalled machine. After that Tailscale
# keeps its login in /var/lib/tailscale; the used key in sops is harmless.
#
# On the machine: tailscale status / ping <host> / netcheck
{ config, lib, ... }:
let
  cfg = config.services.tailnet;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
in
{
  options.services.tailnet = {
    enable = lib.mkEnableOption "the Tailscale client, in our Headscale mesh";

    loginServer = lib.mkOption {
      type = lib.types.str;
      default = "https://tailscale.iztiev.dev";
      description = "The Headscale server.";
    };

    tags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "tag:server" ];
      description = ''
        Tags of this machine. Empty: it belongs to user iztiev. They are set
        by the pre-auth key (./hetzner/anthea.sh key reads them here), so a
        change needs a new key and a re-join.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [{
      assertion = builtins.pathExists hostSecrets;
      message = "services.tailnet: no ${toString hostSecrets} (tailscale-auth-key, from ./hetzner/anthea.sh key <host>).";
    }];

    sops.secrets.tailscale-auth-key.sopsFile = hostSecrets;

    services.tailscale = {
      enable = true;
      # UDP 41641: other machines can reach this one directly more often
      openFirewall = true;
      authKeyFile = config.sops.secrets.tailscale-auth-key.path;
      extraUpFlags = [ "--login-server=${cfg.loginServer}" ];
    };

    networking.firewall.trustedInterfaces = [ config.services.tailscale.interfaceName ];

    # MagicDNS needs systemd-resolved: Tailscale then sends only the
    # ts.iztiev.dev names to its resolver (split DNS) and leaves the rest to
    # the network's DNS. Without it, it would rewrite /etc/resolv.conf and
    # fight NetworkManager over it.
    services.resolved.enable = true;
  };
}
