# xray VLESS/REALITY server (xraya). The client side, on workstations, is
# xray.nix.
#
# REALITY owns TCP 443. Connections from proxy clients (right UUID and shortId)
# are proxied out; everything else (browsers, scanners) is passed, with the
# real client address in a PROXY header (xver 1), to the cover site on
# 127.0.0.1:8443: Caddy in front of Seafile (seafile-server.nix). So the domain
# looks like an ordinary website from outside.
#
# Secrets, all in secrets/hosts/<host>.yaml:
#   domain                          the REALITY serverName (= the Seafile site)
#   xray-reality-private-key        the server's x25519 key
#   xray-reality-public-key         its public half (scripts/xraya.sh puts it
#                                   in share links; the server doesn't use it)
#   xray-client-<name>-id           one UUID per client
#   xray-client-<name>-short-id     one shortId per client
# Client names are hosts/<host>/xray-clients.nix. Add and remove clients with
# ./scripts/xraya.sh, then rebuild the server.
{ config, lib, ... }:
let
  cfg = config.services.xray-server;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  ph = config.sops.placeholder;

  settings = {
    log.loglevel = "warning";
    inbounds = [{
      # IPv4 and IPv6 (dual-stack socket)
      listen = "::";
      port = 443;
      protocol = "vless";
      settings = {
        # email is only a label in the server's logs: clients authenticate
        # with the UUID
        clients = map (name: {
          id = ph."xray-client-${name}-id";
          flow = "xtls-rprx-vision";
          email = name;
        }) cfg.clients;
        decryption = "none";
      };
      streamSettings = {
        network = "tcp";
        security = "reality";
        realitySettings = {
          target = "127.0.0.1:8443";
          xver = 1;
          serverNames = [ ph.domain ];
          privateKey = ph.xray-reality-private-key;
          shortIds = map (name: ph."xray-client-${name}-short-id") cfg.clients;
        };
      };
      sniffing = {
        enabled = true;
        destOverride = [ "http" "tls" "quic" ];
        routeOnly = true;
      };
    }];
    outbounds = [
      { protocol = "freedom"; tag = "direct"; }
      { protocol = "blackhole"; tag = "block"; }
    ];
    routing = {
      domainStrategy = "IPIfNonMatch";
      rules = [
        # Single-label names (localhost, container names): never through the proxy
        { type = "field"; domain = [ "regexp:^[^.]+$" ]; outboundTag = "block"; }
        # Nor the server's own networks
        { type = "field"; ip = [ "geoip:private" ]; outboundTag = "block"; }
        { type = "field"; protocol = [ "bittorrent" ]; outboundTag = "block"; }
      ];
    };
  };
in
{
  options.services.xray-server = {
    enable = lib.mkEnableOption "xray VLESS/REALITY server on TCP 443";
    clients = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[a-z0-9][a-z0-9-]*");
      default = [ ];
      description = "Client names; each has xray-client-<name>-id and -short-id in the host's secrets.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.clients != [ ];
        message = "services.xray-server: no clients (REALITY needs at least one shortId).";
      }
      {
        assertion = builtins.pathExists hostSecrets;
        message = "services.xray-server: no ${toString hostSecrets}.";
      }
    ];

    sops.secrets = lib.genAttrs
      ([ "domain" "xray-reality-private-key" ]
        ++ lib.concatMap (n: [ "xray-client-${n}-id" "xray-client-${n}-short-id" ]) cfg.clients)
      (_: { sopsFile = hostSecrets; });

    # Root-only: the xray unit reads it as root (LoadCredential) and hands
    # the DynamicUser service its own copy.
    sops.templates."xray-server.json" = {
      content = builtins.toJSON settings;
      restartUnits = [ "xray.service" ];
    };

    # nixpkgs' xray service: DynamicUser, CAP_NET_BIND_SERVICE for 443.
    # Geo files (geoip:private) come with the package.
    services.xray = {
      enable = true;
      settingsFile = config.sops.templates."xray-server.json".path;
    };

    networking.firewall.allowedTCPPorts = [ 443 ];
  };
}
