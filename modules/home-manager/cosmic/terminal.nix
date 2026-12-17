{ lib, osConfig, ... }:

let
  # A key in COSMIC Terminal's shortcuts_custom map. The key strings must match
  # its built-in defaults exactly ("C" with Shift, "c" without): bindings are
  # merged by exact key, so a differently-cased override would leave the
  # default bound as well.
  bind = modifiers: key: action: {
    key = {
      modifiers = map (m: { __type = "enum"; variant = m; }) modifiers;
      inherit key;
    };
    value = { __type = "enum"; variant = action; };
  };
in

lib.mkIf osConfig.services.cosmic.enable {
  # ── COSMIC Terminal ──
  # Same keys as Konsole and Zed: Ctrl+C = copy, Ctrl+V = paste,
  # Ctrl+Shift+C = interrupt.
  #
  # COSMIC Terminal has no plain "send ^C" action, and an unbound Ctrl+Shift+C
  # sends nothing at all, so the interrupt uses CopyOrSigint: it sends ^C, unless
  # text is selected, in which case the first press copies and clears the
  # selection. Ctrl+Shift+V keeps its default (paste).
  # Bindings also match by physical key, so they work in the Russian layout.
  wayland.desktopManager.cosmic.configFile."com.system76.CosmicTerm" = {
    version = 1;

    # Same font as Zed's editor and terminal (development/zed.nix). Both sizes are
    # in pixels. Weights and width stay at the defaults (regular/bold, normal).
    entries.font_name = "Izosevka";
    entries.font_size = 20;

    entries.shortcuts_custom = {
      __type = "map";
      value = [
        (bind [ "Ctrl" ] "c" "Copy")
        (bind [ "Ctrl" ] "v" "Paste")
        (bind [ "Ctrl" "Shift" ] "C" "CopyOrSigint")
      ];
    };
  };
}
