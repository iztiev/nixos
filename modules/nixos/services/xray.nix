{ config, pkgs, lib, ... }:
let
  hostSecrets = ../../../secrets/hosts + "/${config.networking.hostName}.yaml";
in
{
  options.services.xray-custom.enable =
    lib.mkEnableOption "xray VLESS/REALITY proxy (SOCKS on :10808, HTTP on :10809)";

  config = lib.mkIf config.services.xray-custom.enable {
    # Install xray package
    environment.systemPackages = with pkgs; [ xray ];

    # VLESS/REALITY secrets. The server is shared (workstation file); each
    # machine has its own client identity, in secrets/hosts/<hostname>.yaml.
    assertions = [{
      assertion = builtins.pathExists hostSecrets;
      message = "services.xray-custom: no ${toString hostSecrets} with this machine's "
        + "vless-id, vless-email, vless-public-key and vless-short-id.";
    }];

    sops.secrets = {
      vless-address.sopsFile = ../../../secrets/workstation.yaml;
      vless-port.sopsFile = ../../../secrets/workstation.yaml;
      vless-id.sopsFile = hostSecrets;
      vless-email.sopsFile = hostSecrets;
      vless-public-key.sopsFile = hostSecrets;
      vless-short-id.sopsFile = hostSecrets;
    };

    # Create Xray config with SOPS secrets
    sops.templates."xray-config.json" = {
      owner = "xray";
      group = "xray";
      mode = "0440";
      content = ''
        {
          "log": {
            "loglevel": "warning"
          },
          "inbounds": [
            {
              "tag": "socks-in",
              "listen": "127.0.0.1",
              "port": 10808,
              "protocol": "socks",
              "settings": {
                "auth": "noauth",
                "udp": true,
                "ip": "127.0.0.1"
              },
              "sniffing": {
                "enabled": true,
                "destOverride": [
                  "http",
                  "tls",
                  "quic"
                ],
                "routeOnly": true
              }
            },
            {
              "tag": "http-in",
              "listen": "127.0.0.1",
              "port": 10809,
              "protocol": "http",
              "sniffing": {
                "enabled": true,
                "destOverride": [
                  "http",
                  "tls"
                ],
                "routeOnly": true
              }
            }
          ],
          "outbounds": [
            {
              "tag": "proxy",
              "protocol": "vless",
              "settings": {
                "vnext": [
                  {
                    "address": "${config.sops.placeholder.vless-address}",
                    "port": ${config.sops.placeholder.vless-port},
                    "users": [
                      {
                        "id": "${config.sops.placeholder.vless-id}",
                        "encryption": "none",
                        "flow": "xtls-rprx-vision",
                        "email": "${config.sops.placeholder.vless-email}"
                      }
                    ]
                  }
                ]
              },
              "streamSettings": {
                "network": "tcp",
                "security": "reality",
                "realitySettings": {
                  "serverName": "${config.sops.placeholder.vless-address}",
                  "fingerprint": "chrome",
                  "publicKey": "${config.sops.placeholder.vless-public-key}",
                  "shortId": "${config.sops.placeholder.vless-short-id}",
                  "spiderX": ""
                }
              }
            },
            {
              "tag": "direct",
              "protocol": "freedom"
            }
          ],
          "routing": {
            "domainStrategy": "AsIs",
            "rules": [
              {
                "type": "field",
                "domain": [
                  "domain:${config.sops.placeholder.vless-address}",
                  "domain:anthropic.com",
                  "domain:claude.ai",
                  "domain:claude.com",
                  "domain:yandex.com",
                  "domain:d-cd.net",
                  "domain:kz",
                  "domain:ru",
                  "domain:youtube.com",
                  "domain:youtu.be",
                  "domain:ytimg.com",
                  "domain:yt.be",
                  "domain:googlevideo.com",
                  "domain:youtube-nocookie.com",
                  "domain:youtube-ui.l.google.com",
                  "domain:youtubeembedded.com",
                  "domain:youtubei.googleapis.com",
                  "domain:yt3.ggpht.com",
                  "domain:yt3.googleusercontent.com",
                  "domain:vk.com",
                  "domain:vkusercontent.com",
                  "domain:vk.me",
                  "domain:vkuseraudio.net",
                  "domain:vkuservideo.net",
                  "domain:userapi.com",
                  "domain:vk-cdn.net",
                  "domain:vk.cc",
                  "domain:vkontakte.ru",
                  "domain:google.com",
                  "domain:google.ru",
                  "domain:google.kz",
                  "domain:googleapis.com",
                  "domain:googleusercontent.com",
                  "domain:gstatic.com",
                  "domain:ggpht.com",
                  "domain:google-analytics.com",
                  "domain:googletagmanager.com",
                  "domain:googlesyndication.com",
                  "domain:googleadservices.com",
                  "domain:doubleclick.net",
                  "domain:gmail.com",
                  "domain:gmail.googleapis.com",
                  "domain:googlemail.com",
                  "domain:google.com.kz",
                  "domain:2gis.kz",
                  "domain:2gis.com",
                  "domain:2gis.ru"
                ],
                "outboundTag": "direct"
              },
              {
                "type": "field",
                "ip": [
                  "127.0.0.0/8",
                  "10.0.0.0/8",
                  "172.16.0.0/12",
                  "192.168.0.0/16",
                  "169.254.0.0/16",
                  "::1/128",
                  "fc00::/7",
                  "fe80::/10"
                ],
                "outboundTag": "direct"
              },
              {
                "type": "field",
                "network": "tcp,udp",
                "outboundTag": "proxy"
              }
            ]
          }
        }
      '';
    };

    # Create xray user and group
    users.users.xray = {
      isSystemUser = true;
      group = "xray";
    };
    users.groups.xray = { };

    # Custom systemd service
    systemd.services.xray-vless = {
      description = "Xray VLESS/REALITY Proxy";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "xray";
        Group = "xray";
        ExecStart = "${pkgs.xray}/bin/xray run -c ${config.sops.templates."xray-config.json".path}";
        Restart = "on-failure";
        RestartSec = "5s";

        # Hardening. Both inbounds listen on loopback above 1024, so the service
        # needs no capabilities at all.
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
        AmbientCapabilities = [ ];
        CapabilityBoundingSet = [ ];
      };
    };
  };
}
