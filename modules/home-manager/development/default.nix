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
    # user.email comes from the sops template /run/secrets/rendered/gitconfig-email,
    # on hosts with the personal secrets (modules/nixos/services/sops.nix)
    includes = lib.optional osConfig.secrets.personal.enable
      { path = osConfig.sops.templates."gitconfig-email".path; };
    settings = {
      user.name = "Timur Izmagambetov";
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };
}
