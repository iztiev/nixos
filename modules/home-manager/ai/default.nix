{ pkgs, ... }: {
  home.packages = with pkgs; [
    # From the nix-claude-code overlay (flake.nix), not nixpkgs: it tracks
    # upstream releases far more closely than nixpkgs does.
    claude-code

    # From the claude-desktop overlay (flake.nix). The plain package, not the
    # flake's FHS variant: that adds QEMU (~1.5 GB) for Cowork's VM, and runs
    # the app in a container where Claude Code sessions it starts get no sudo
    # and no /etc/ssh. So here Cowork reports missing virtualization tools.
    claude-desktop
  ];
}
