{ lib, osConfig, ... }:

# GTK apps (Firefox, ...) draw their own title bars and take the buttons not
# from COSMIC but from GNOME's button-layout setting (dconf), which the desktop
# portal hands to them on Wayland; settings.ini is the fallback without the
# portal. Unset, GNOME's default shows only "close". Same buttons as COSMIC's
# windows: minimize, maximize, close on the right.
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
  dconf.settings."org/gnome/desktop/wm/preferences".button-layout =
    ":minimize,maximize,close";
}
