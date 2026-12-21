# The public web front (xraya): Caddy behind the xray REALITY server
# (xray-server.nix). xray owns TCP 443 and passes everything that isn't a proxy
# client to Caddy on 127.0.0.1:8443, with a PROXY header carrying the real
# client address. Sites are Caddy virtual hosts; the Seafile site (the
# `domain` secret, also xray's cover site) is forwarded to the Seafile server
# over the Hetzner private network.
#
#   :443  xray ──> 127.0.0.1:8443 Caddy ──> <seafileUpstream>  (freya, private network)
#   :80   Caddy: ACME HTTP-01 challenges, everything else redirected to https
#
# Secrets, in secrets/hosts/<host>.yaml: domain (the Seafile site), acme-email.
{ config, lib, ... }:
let
  cfg = config.services.web-front;
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
  ph = config.sops.placeholder;
in
{
  options.services.web-front = {
    enable = lib.mkEnableOption "Caddy behind xray as the public web front";

    seafileUpstream = lib.mkOption {
      type = lib.types.str;
      example = "10.0.0.5:8000";
      description = "Where the Seafile site goes (services.seafile-server on another server).";
    };
  };

  config = lib.mkIf cfg.enable {
    sops.secrets = lib.genAttrs [ "domain" "acme-email" ] (_: { sopsFile = hostSecrets; });

    # The domain stays out of this public repo and the world-readable Nix
    # store: Caddy reads it from the environment ({$SEAFILE_HOSTNAME}).
    sops.templates."caddy.env" = {
      owner = config.services.caddy.user;
      content = ''
        SEAFILE_HOSTNAME=${ph.domain}
        ACME_EMAIL=${ph.acme-email}
      '';
      restartUnits = [ "caddy.service" ];
    };

    services.caddy = {
      enable = true;
      environmentFile = config.sops.templates."caddy.env".path;
      globalConfig = ''
        email {$ACME_EMAIL}
        https_port 8443
        auto_https disable_redirects

        servers :8443 {
          listener_wrappers {
            # xray passes the real client address in a PROXY header (xver 1)
            proxy_protocol {
              timeout 5s
              allow 127.0.0.1/32
            }
            tls
          }
          protocols h1 h2
        }
      '';
      # 8443 isn't opened in the firewall: only xray, on this machine, reaches
      # it. Other sites (virtualHosts in the host's config) redirect http by
      # hand too (auto_https disable_redirects).
      extraConfig = ''
        http://{$SEAFILE_HOSTNAME} {
          redir https://{$SEAFILE_HOSTNAME}{uri} permanent
        }

        {$SEAFILE_HOSTNAME} {
          reverse_proxy ${cfg.seafileUpstream} {
            flush_interval -1
            transport http {
              read_timeout 1h
              write_timeout 1h
            }
          }
        }
      '';
    };

    networking.firewall.allowedTCPPorts = [ 80 ];
  };
}
