{ config, lib, pkgs, ... }: {
  options.development.zed.enable = lib.mkEnableOption "Zed editor";

  config = lib.mkIf config.development.zed.enable {
    programs.zed-editor = {
      enable = true;

      # Installed by Zed on first start
      extensions = [
        "nix"          # Nix language support
        "git-firefly"  # .gitignore, .gitattributes, commit messages
        "catppuccin-icons"  # Catppuccin file icons (the color theme is below)
      ];

      # Catppuccin color themes (Mauve accent) as a local theme file, not the
      # extension: Zed loads ~/.config/zed/themes at startup, so the first start
      # is already in Mocha instead of switching once an extension downloads.
      # Pinned to catppuccin/zed v0.2.27.
      themes.catppuccin-mauve = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/catppuccin/zed/83fe57ba356a3b4dc4ac78b8d98d8ae95e093e45/themes/catppuccin-mauve.json";
        hash = "sha256-uPE9yx6RT1WWZszww5+iLZ0IrruEYddfiOBaA7uewbE=";
      };

      userSettings = {
        # Catppuccin Mocha, matching COSMIC (cosmic/catppuccin.nix). Fixed to
        # the dark flavor regardless of the system's light/dark mode.
        theme = {
          mode = "dark";
          dark = "Catppuccin Mocha";
          light = "Catppuccin Latte";
        };
        icon_theme = "Catppuccin Mocha";

        buffer_font_family = "Izosevka";
        buffer_font_size = 18;
        terminal = {
          font_family = "Izosevka";
          font_size = 18;
        };
        telemetry = {
          diagnostics = false;
          metrics = false;
        };
      };

      # Terminal keys, same as Konsole:
      # Ctrl+C = copy, Ctrl+V = paste, Ctrl+Shift+C = interrupt (send ^C)
      userKeymaps = [
        {
          context = "Terminal";
          bindings = {
            "ctrl-c" = "terminal::Copy";
            "ctrl-v" = "terminal::Paste";
            "ctrl-shift-c" = [ "terminal::SendKeystroke" "ctrl-c" ];
          };
        }
      ];
    };
  };
}
