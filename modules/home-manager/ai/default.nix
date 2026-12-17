{ pkgs, ... }: {
  home.packages = with pkgs; [
    # From the nix-claude-code overlay (flake.nix), not nixpkgs: it tracks
    # upstream releases far more closely than nixpkgs does.
    claude-code
  ];
}
