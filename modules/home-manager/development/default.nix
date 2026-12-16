{ pkgs, ... }: {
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
    # user.email is set via sops template at ~/.config/git/config-email
    includes = [
      { path = "~/.config/git/config-email"; }
    ];
    settings = {
      user.name = "Timur Izmagambetov";
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };
}
