{ osConfig, ... }: {
  imports = [
    ./idle.nix
    ./input.nix
    ./tray.nix
    ./panels.nix
    ./gtk.nix
    ./keyboard-backlight.nix
    ./style.nix
    ./catppuccin.nix
    ./files.nix
    ./terminal.nix
  ];

  # Declarative COSMIC settings via cosmic-manager, applied only while COSMIC is
  # the active desktop (the KDE modules gate on services.kde.enable the same way).
  # Settings are written with cosmic-ctl at activation: undeclared settings are
  # left alone, and resetFiles stays off so nothing changed in COSMIC Settings
  # gets wiped on rebuild.
  wayland.desktopManager.cosmic.enable = osConfig.services.cosmic.enable;
}
