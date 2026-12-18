{ inputs, config, pkgs, lib, ... }:
{
    imports = [
        inputs.sops-nix.nixosModules.sops
    ];

    # The core part (age key, user passwords) is needed by every host. The
    # personal part (emails, Nexus credentials, SSH private keys, and the
    # git/netrc/npm/pip files built from them) belongs on workstations only.
    # Home Manager's secrets-links.nix and git include follow this option.
    options.secrets.personal.enable =
        lib.mkEnableOption "personal workstation secrets (emails, Nexus, SSH private keys)";

    # Every secret value in secrets.yaml must be a YAML string: sops-install-secrets
    # rejects ints/bools ("the value of key '' is not a string") before rendering any
    # template, so quote numeric values like ports. `sops set` writes them correctly:
    #   sops set secrets.yaml '["vless-port"]' '"443"'
    #
    # No secret or template here may set `path` under /home/iztiev. sops-nix runs
    # as root before Home Manager, and would create missing parents (~/.ssh,
    # ~/.config, ...) owned by root. Everything stays in /run/secrets, and
    # modules/home-manager/secrets-links.nix links it into $HOME as iztiev.
    config = lib.mkMerge [
      {
        sops = {
            age.keyFile = "/var/lib/sops-nix/key.txt";

            defaultSopsFile = ../../secrets.yaml;
            validateSopsFiles = false;

            secrets = {
                iztiev-password = {};
                root-password = {};
            };
        };

        environment.systemPackages = with pkgs; [
            age
            sops
        ];
      }

      (lib.mkIf config.secrets.personal.enable {
        sops = {
            secrets = {
                email-gmail = {
                    owner = "iztiev";
                    mode = "0400";
                };
                email-work = {
                    owner = "iztiev";
                    mode = "0400";
                };
                email-proton = {
                    owner = "iztiev";
                    mode = "0400";
                };
                email-megahost = {
                    owner = "iztiev";
                    mode = "0400";
                };
                nexus-login = {
                    owner = "iztiev";
                    mode = "0400";
                };
                nexus-password = {
                    owner = "iztiev";
                    mode = "0400";
                };
                nexus-npm-auth = {
                    owner = "iztiev";
                    mode = "0400";
                };
                "private_keys/id_dilcher" = {
                    owner = "iztiev";
                    mode = "0400";
                };
                "private_keys/id_github" = {
                    owner = "iztiev";
                    mode = "0400";
                };
                "private_keys/id_hetzner" = {
                    owner = "iztiev";
                    mode = "0400";
                };
                "private_keys/id_iztiev" = {
                    owner = "iztiev";
                    mode = "0400";
                };
                "private_keys/id_megahost" = {
                    owner = "iztiev";
                    mode = "0400";
                };
            };

            # Git config include with the secret email (read by programs.git.includes)
            templates."gitconfig-email" = {
                owner = "iztiev";
                mode = "0400";
                content = ''
                    [user]
                        email = ${config.sops.placeholder.email-gmail}
                '';
            };

            # Create .netrc file with nexus credentials
            templates."netrc" = {
                owner = "iztiev";
                mode = "0600";
                content = ''
                    machine nexus.env.liquidvu.com
                    	login ${config.sops.placeholder.nexus-login}
                    	password ${config.sops.placeholder.nexus-password}
                '';
            };

            # Create .npmrc file with nexus registry
            templates."npmrc" = {
                owner = "iztiev";
                mode = "0600";
                content = ''
                    registry=https://nexus.env.liquidvu.com/repository/npm-all/
                    email=${config.sops.placeholder.email-work}
                    always-auth=true
                    //nexus.env.liquidvu.com/repository/npm-all/:_auth=${config.sops.placeholder.nexus-npm-auth}
                '';
            };

            # Create pip.conf file with nexus pypi registry
            templates."pip-conf" = {
                owner = "iztiev";
                mode = "0600";
                content = ''
                    [global]
                    index = https://nexus.env.liquidvu.com/repository/pypi-all/pypi
                    index-url = https://nexus.env.liquidvu.com/repository/pypi-all/simple
                    keyring-provider = subprocess
                '';
            };
        };
      })
    ];
}
