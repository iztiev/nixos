# multiclaude: a tmux session with four panes for Claude Code agents that keep
# working while nobody is connected. In each pane cd to a project and start
# claude; detach (Ctrl+B d) or just drop the SSH connection, and `multiclaude`
# later brings the same session back, agents still running. Survives
# disconnects, not reboots.
#
#   multiclaude          the "claude" session: attach, or create it
#   multiclaude <name>   another session of its own, e.g. per client
#   multiclaude ls       list the sessions
{ config, pkgs, ... }:
let
  home = config.home.homeDirectory;
  projects = "${home}/Projects/github";

  # "  <branch>" for a folder in a git repo (a short commit id when detached),
  # nothing elsewhere
  gitBranch = pkgs.writeShellScript "tmux-git-branch" ''
    cd "$1" 2>/dev/null || exit 0
    b=$(${pkgs.git}/bin/git branch --show-current 2>/dev/null) || exit 0
    [ -n "$b" ] || b=$(${pkgs.git}/bin/git rev-parse --short HEAD 2>/dev/null) || exit 0
    [ -n "$b" ] && printf '  %s' "$b"
  '';
in
{
  programs.tmux = {
    enable = true;
    mouse = true;              # click a pane to focus it, drag borders, scroll
    historyLimit = 50000;      # agents print a lot
    escapeTime = 0;            # no delay after Esc (Claude Code uses it)
    baseIndex = 1;
    terminal = "tmux-256color";
    extraConfig = ''
      # Shift+Enter and other modified keys reach Claude Code
      set -s extended-keys on
      set -as terminal-features 'xterm*:extkeys'
      # True colour in the terminals used here
      set -as terminal-features ',xterm*:RGB'
      # Attached from a phone and a laptop: size to the one in use, not the smallest
      set -g window-size latest
      # Each pane's border: its number, its folder and its git branch, e.g.
      # " 2  iztiev/nixos  main ". Projects under
      # ~/Projects/github show as owner/repo, anything else as a path from ~.
      # The branch is re-read every 5 s (status-interval). The active pane's
      # border is highlighted.
      set -g pane-border-status top
      set -g pane-border-format ' #{pane_index}  #{s|^${projects}/||;s|^${home}|~|:pane_current_path}#(${gitBranch} "#{pane_current_path}") '
      set -g status-interval 5

      # Borders as shaded bars (Catppuccin Macchiato, like Kitty), so where a
      # pane ends is clear: the label line above each pane is a band, not a
      # grey line like the text. The active pane's in green.
      set -g pane-border-lines heavy
      set -g pane-border-style 'fg=#6e738d,bg=#363a4f'
      set -g pane-active-border-style 'fg=#a6da95,bg=#363a4f,bold'

      # An empty row between the bottom panes and the status bar: the status
      # bar gets two lines, the upper one blank in the terminal's colours
      # (back to the defaults first, so sourcing this again doesn't copy the blank)
      set -g status 2
      set -gu status-format
      set -gF status-format[1] '#{status-format[0]}'
      set -g status-format[0] '#[fill=terminal]'
    '';
  };

  home.packages = [
    (pkgs.writeShellApplication {
      name = "multiclaude";
      runtimeInputs = [ pkgs.tmux ];
      text = ''
        session=''${1:-claude}

        if [ "$session" = ls ]; then
          tmux ls 2>/dev/null || echo "no sessions"
          exit 0
        fi

        if ! tmux has-session -t "=$session" 2>/dev/null; then
          # Four panes, tiled 2x2, each starting in $HOME
          tmux new-session -d -s "$session" -c "$HOME"
          for _ in 1 2 3; do
            tmux split-window -t "=$session:" -c "$HOME"
            tmux select-layout -t "=$session:" tiled
          done
          tmux select-pane -t "=$session:.1"
        fi

        # From inside tmux switch to it; else attach (other clients stay
        # attached: a stale SSH connection doesn't block this one)
        if [ -n "''${TMUX:-}" ]; then
          exec tmux switch-client -t "=$session"
        else
          exec tmux attach-session -t "=$session"
        fi
      '';
    })
  ];
}
