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

    # Google's Antigravity, from the llm-agents overlay (flake.nix). agy is
    # the terminal agent for personal Google accounts (free, AI Pro/Ultra);
    # Gemini CLI now serves only enterprise Code Assist, so it's not here.
    llm-agents.antigravity-cli  # agy
    llm-agents.antigravity-hub  # the Antigravity app
  ];
}
