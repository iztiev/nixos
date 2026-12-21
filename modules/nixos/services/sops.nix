{ inputs, config, pkgs, lib, ... }:
{
    imports = [
        inputs.sops-nix.nixosModules.sops
    ];

    # Secrets are split by who may read them (recipients in .sops.yaml):
    #   secrets/common.yaml       every host: user passwords, git commit email,
    #                             the GitHub SSH key
    #   secrets/workstation.yaml  workstations: emails, Nexus credentials, SSH
    #                             private keys (+ the git/netrc/npm/pip files
    #                             built from them), VLESS server, WiFi
    #   secrets/hosts/<host>.yaml one machine: its SSH key id_<host> (below),
    #                             its VLESS client identity (xray.nix)
    # The personal part follows this option, and so do Home Manager's
    # secrets-links.nix and git include.
    options.secrets.personal.enable =
        lib.mkEnableOption "personal workstation secrets (emails, Nexus, SSH private keys)";

    # Every secret value must be a YAML string: sops-install-secrets
    # rejects ints/bools ("the value of key '' is not a string") before rendering any
    # template, so quote numeric values like ports. `sops set` writes them correctly:
    #   sops set secrets/workstation.yaml '["vless-port"]' '"443"'
    #
    # No secret or template here may set `path` under /home/iztiev. sops-nix runs
    # as root before Home Manager, and would create missing parents (~/.ssh,
    # ~/.config, ...) owned by root. Everything stays in /run/secrets, and
    # modules/home-manager/secrets-links.nix links it into $HOME as iztiev.
    config = lib.mkMerge [
      {
        sops = {
            # Each host decrypts with its own SSH host key, converted to an age
            # key at activation; its age recipient is listed in .sops.yaml. No
            # shared key on disk: the admin key that decrypts everything stays
            # with the person editing secrets. (The host key is created by
            # install.sh before installing, so secrets work from the first boot.)
            age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
            age.keyFile = null;
            gnupg.sshKeyPaths = [ ];   # no GPG: don't import the RSA host key

            defaultSopsFile = ../../../secrets/common.yaml;
            validateSopsFiles = false;

            secrets = {
                iztiev-password = {};
                root-password = {};
                # iztiev's: Home Manager reads it for ~/.ssh/id_github.pub
                git-email = {
                    owner = "iztiev";
                    mode = "0400";
                };
                # GitHub SSH key: every machine pulls and pushes this repo.
                # ~/.ssh/id_github (Home Manager ssh/default.nix), and
                # /etc/ssh/ssh_config for hosts without Home Manager (roles/common.nix)
                "private_keys/id_github" = {
                    owner = "iztiev";
                    mode = "0400";
                };
            };

            # Git identity, included from /etc/gitconfig (roles/common.nix) on
            # every host, so any machine can commit. Readable by all: it only
            # keeps the address out of this public repo, not from local users.
            templates."gitconfig-identity" = {
                mode = "0444";
                content = ''
                    [user]
                        name = Timur Izmagambetov
                        email = ${config.sops.placeholder.git-email}
                '';
            };
        };

        # Editing tools; minimal servers only decrypt (sops-install-secrets)
        environment.systemPackages = lib.mkIf (!config.roles.minimal.enable) (with pkgs; [
            age
            sops
        ]);
      }

      # This machine's own SSH login key, id_<host>, from secrets/hosts/<host>.yaml
      # (only this host and the admin key decrypt it), so it survives reinstalls.
      # Its public half is keys/users/<host>.pub, authorized on every machine
      # (roles/common.nix). Home Manager links it to ~/.ssh (ssh/default.nix).
      (let host = config.networking.hostName; in
      lib.mkIf (builtins.pathExists (../../../keys/users + "/${host}.pub")) {
        sops.secrets."id_${host}" = {
            sopsFile = ../../../secrets/hosts + "/${host}.yaml";
            owner = "iztiev";
            mode = "0400";
        };
      })

      (lib.mkIf config.secrets.personal.enable {
        sops = {
            secrets = lib.mapAttrs (_: s: { sopsFile = ../../../secrets/workstation.yaml; } // s) {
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
