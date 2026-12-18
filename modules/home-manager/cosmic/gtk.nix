{ lib, osConfig, ... }:

# GTK apps (Firefox, ...) draw their own title bars and take the buttons from
# settings.ini, not from COSMIC; without it GTK shows only "close". Same
# buttons as COSMIC's windows: minimize, maximize, close on the right.
#
# Replaces rhea's old settings.ini left over from KDE (Breeze icons and
# cursors, Noto Sans 10): fonts now follow fontconfig (roles/desktop.nix).
let
  settings = ''
    [Settings]
    gtk-application-prefer-dark-theme=true
    gtk-decoration-layout=:minimize,maximize,close
  '';
in
lib.mkIf osConfig.services.cosmic.enable {
  xdg.configFile."gtk-3.0/settings.ini" = { text = settings; force = true; };
  xdg.configFile."gtk-4.0/settings.ini" = { text = settings; force = true; };
}
