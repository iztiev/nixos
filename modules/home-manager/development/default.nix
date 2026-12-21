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
