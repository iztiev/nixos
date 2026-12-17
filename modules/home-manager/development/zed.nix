{ config, lib, ... }: {
  options.development.zed.enable = lib.mkEnableOption "Zed editor";

  config = lib.mkIf config.development.zed.enable {
    programs.zed-editor = {
      enable = true;

      # Installed by Zed on first start
      extensions = [
        "nix"          # Nix language support
        "git-firefly"  # .gitignore, .gitattributes, commit messages
      ];

      userSettings = {
        buffer_font_family = "Izosevka";
        buffer_font_size = 20;
        terminal = {
          font_family = "Izosevka";
          font_size = 20;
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
