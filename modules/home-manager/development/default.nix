{ pkgs, lib, osConfig, ... }: {
  imports = [
    ./go.nix
    ./python.nix
    ./web.nix
    ./zed.nix
  ];

  # Enable all by default
  development.go.enable = true;
  development.python.enable = true;
  development.web.enable = true;
  development.zed.enable = osConfig.roles.desktop.enable;   # GUI editor

  home.packages = with pkgs; [
    gh

    # develop <name>: a project's dev shell, nix develop ~/nixos#<name>
    # (devshells/<name>.nix); more words go to nix develop (e.g. -c cmd).
    # Without a name: the list.
    (writeShellApplication {
      name = "develop";
      text = ''
        repo=$HOME/nixos
        if [ $# -eq 0 ]; then
          echo "develop <name>, one of:"
          nix eval --raw "$repo#devShells.${pkgs.stdenv.hostPlatform.system}" \
            --apply 's: builtins.concatStringsSep "\n" (builtins.attrNames s)' | sed 's/^/  /'
          echo
          exit 1
        fi
        name=$1
        shift
        exec nix develop "$repo#$name" "$@"
      '';
    })

    # Build Tools
    gcc
  ];

  # ── Git ──
  programs.git = {
    enable = true;
    # user.name and user.email: /etc/gitconfig, on every host (roles/common.nix)
    settings = {
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };
}
