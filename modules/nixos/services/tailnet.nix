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
# Identity: Headscale knows a machine by its machine key, which Tailscale
# keeps in /var/lib/tailscale and a reinstall would wipe (the machine would
# then join as a new one, <host>-1, with a new IP). So the machine key is in
# secrets/hosts/<host>.yaml (tailscale-machine-key) and put in place before
# tailscaled starts: a reinstalled machine is the same machine to Headscale,
# with its name and IPs. If the state there has another machine key, it is
# replaced (a fresh login with the right identity).
#
# Joining: a reusable pre-auth key (valid 50 years, tailscale-auth-key, same
# file), used whenever the machine isn't logged in: first boot, and after a
# reinstall. Both are made by ./hetzner/anthea.sh key <host>.
#
# On the machine: tailscale status / ping <host> / netcheck
{ config, lib, pkgs, ... }:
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
      message = "services.tailnet: no ${toString hostSecrets} (tailscale keys, from ./hetzner/anthea.sh key <host>).";
    }];

    sops.secrets.tailscale-auth-key.sopsFile = hostSecrets;
    sops.secrets.tailscale-machine-key.sopsFile = hostSecrets;

    # The machine key from sops into tailscaled's state, before it starts.
    # The state stores it base64-encoded under _machinekey.
    systemd.services.tailscaled.path = [ pkgs.jq pkgs.coreutils ];
    systemd.services.tailscaled.preStart = ''
      state=/var/lib/tailscale/tailscaled.state
      want=$(tr -d "\n" < ${config.sops.secrets.tailscale-machine-key.path} | base64 -w0)
      have=$(jq -r '._machinekey // empty' "$state" 2>/dev/null || true)
      if [ "$have" != "$want" ]; then
        echo "Setting the machine key from sops (fresh state)"
        install -m 0600 /dev/null "$state.new"
        jq -n --arg mk "$want" '{ _machinekey: $mk }' > "$state.new"
        mv "$state.new" "$state"
      fi
    '';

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
