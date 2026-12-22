{ lib, osConfig, ... }:

lib.mkIf osConfig.services.cosmic.enable {
  # ── Kitty, the terminal ──
  # Instead of COSMIC Terminal, which sends the same key for Shift+Enter as for
  # Enter, so Shift+Enter submitted the prompt in Claude Code instead of
  # starting a new line. Kitty tells them apart (kitty keyboard protocol).
  programs.kitty = {
    enable = true;

    # Same font as Zed (development/zed.nix). Kitty counts in points: 13.5 pt =
    # 18 px, the size COSMIC Terminal had (Zed: 20 px).
    font = {
      name = "Izosevka";
      size = 13.5;
    };

    # Catppuccin Macchiato, like COSMIC, Zed and Chromium (kitty-themes)
    themeFile = "Catppuccin-Macchiato";

    # Same keys as Konsole and Zed: Ctrl+C = copy, Ctrl+V = paste,
    # Ctrl+Shift+C = interrupt (copies instead while text is selected).
    # Kitty matches shortcuts by the Latin key too, so they work in the Russian layout.
    keybindings = {
      "ctrl+c" = "copy_to_clipboard";
      "ctrl+v" = "paste_from_clipboard";
      "ctrl+shift+c" = "copy_or_interrupt";
      # Shift+Enter as ESC Enter (= Alt+Enter), which Claude Code takes as a new
      # line. Directly in Kitty it would tell Shift+Enter apart anyway, but not
      # through tmux (multiclaude, also over SSH): tmux can't ask Kitty for
      # modified keys, so it got a plain Enter and sent the prompt.
      "shift+enter" = "send_text all \\x1b\\r";
    };

    settings = {
      update_check_interval = 0;   # updates come from nixpkgs
      enable_audio_bell = false;
      # Space between the text and the window's edges (points: top/bottom,
      # left/right), so the last line doesn't sit on the bottom edge
      window_padding_width = "6 8";
    };
  };

  # Super+T and "open in terminal" start Kitty
  wayland.desktopManager.cosmic.systemActions = {
    __type = "map";
    value = [{
      key = { __type = "enum"; variant = "Terminal"; };
      value = "kitty";
    }];
  };
}
