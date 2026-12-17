{ lib, pkgs, osConfig, ... }:

# COSMIC's tray (StatusArea applet) only shows StatusNotifierItem (D-Bus) icons.
# X11 apps such as NCALayer (Java AWT) use the older XEmbed tray protocol, and
# under COSMIC nothing owns the X11 tray, so Java reports "no system tray" and
# never creates the icon. KDE's xembedsniproxy owns that tray on Xwayland and
# re-publishes each icon as a StatusNotifierItem. It is the same bridge Plasma
# runs; most of its Qt/KF6 dependencies are already in the system closure.
#
# An app only looks for the tray when it starts, so apps started before the
# proxy (e.g. at the same login) need a restart to show their icon.
lib.mkIf osConfig.services.cosmic.enable {
  systemd.user.services.xembedsniproxy = {
    Unit = {
      Description = "XEmbed to StatusNotifierItem tray bridge";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${pkgs.kdePackages.plasma-workspace}/bin/xembedsniproxy";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
