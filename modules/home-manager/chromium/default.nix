{ pkgs, ... }:

let
  # Official Catppuccin themes (github.com/catppuccin/chrome), as unpacked
  # folders. Pinned; bump rev and hash to update.
  catppuccin = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "chrome";
    rev = "2162917a85c7c91b52526e6560ad9e95ac0ccf8f";
    hash = "sha256-epGXAA5GXNZulpjTIH9+apz9V6jVmbHKKY08Gt04/xE=";
  };
in
{
  # ── Chromium with Catppuccin ──
  programs.chromium = {
    enable = true;

    # Catppuccin Macchiato (Mauve), matching COSMIC and Zed. Loaded at every
    # start from the folder above: no Web Store download, nothing to approve.
    # The Chromium launcher (menu, panel) always passes this. --load-extension
    # works in Chromium; Google Chrome dropped it.
    commandLineArgs = [
      "--load-extension=${catppuccin}/themes/macchiato/mauve"
    ];
  };
}
