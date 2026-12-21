{ pkgs, lib, osConfig, ... }: {
  imports = [ ./multiclaude.nix ];   # tmux with four Claude Code panes

  # All from the llm-agents overlay (flake.nix), not nixpkgs: it tracks
  # upstream releases far more closely than nixpkgs does.
  home.packages = with pkgs.llm-agents; [
    claude-code

    # Token usage and cost reports from the agents' local logs (Claude Code,
    # agy, ...): ccusage daily / monthly / session / blocks (5-hour windows).
    ccusage
  ] ++ lib.optionals osConfig.roles.desktop.enable [   # GUI apps: workstations only
    # Runs in a container (bubblewrap) that also holds the tools for Cowork's
    # VM. Claude Code sessions started from the app inherit it, so sudo does
    # not work in them; host /etc (SSH, git config) is passed through.
    claude-desktop

    # Google's Antigravity. agy is the terminal agent for personal Google
    # accounts (free, AI Pro/Ultra); Gemini CLI now serves only enterprise
    # Code Assist, so it's not here.
    antigravity-cli  # agy
    antigravity-hub  # the Antigravity app
  ];
}
