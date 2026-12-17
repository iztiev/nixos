{ pkgs, osConfig, ... }: {
  imports = [
    ./go.nix
    ./python.nix
    ./vscodium.nix
    ./web.nix
    ./zed.nix
  ];

  # Enable all by default
  development.go.enable = true;
  development.python.enable = true;
  development.vscodium.enable = true;
  development.web.enable = true;
  development.zed.enable = true;

  home.packages = with pkgs; [
    claude-code
    gh

    # Build Tools
    gcc
  ];

  # ── Git ──
  programs.git = {
    enable = true;
    # user.email comes from the sops template /run/secrets/rendered/gitconfig-email
    includes = [
      { path = osConfig.sops.templates."gitconfig-email".path; }
    ];
    settings = {
      user.name = "Timur Izmagambetov";
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };
}
