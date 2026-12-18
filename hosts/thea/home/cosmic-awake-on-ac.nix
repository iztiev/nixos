{ lib, pkgs, osConfig, ... }:

# On the charger thea doesn't sleep, turn its screen off or lock on idle; on
# battery COSMIC's usual timers apply. cosmic-idle drops all three of its
# timers while an app holds an org.freedesktop.ScreenSaver inhibit (as a video
# player does), and COSMIC locks only when that timer turns the screen off.
# This service holds such an inhibit while UPower says thea is on AC, and lets
# it go on battery. Locking by hand (Super+Escape) and the lid still work.
let
  awake = pkgs.writers.writePython3 "awake-on-ac" {
    libraries = [ pkgs.python3Packages.jeepney ];
  } ''
    from jeepney import DBusAddress, MatchRule, Properties, new_method_call
    from jeepney.bus_messages import message_bus
    from jeepney.io.blocking import open_dbus_connection, Proxy

    UPOWER = DBusAddress("/org/freedesktop/UPower",
                         bus_name="org.freedesktop.UPower",
                         interface="org.freedesktop.UPower")
    SAVER = DBusAddress("/org/freedesktop/ScreenSaver",
                        bus_name="org.freedesktop.ScreenSaver",
                        interface="org.freedesktop.ScreenSaver")

    system = open_dbus_connection(bus="SYSTEM")
    session = open_dbus_connection(bus="SESSION")
    cookie = None


    def on_battery():
        reply = system.send_and_get_reply(Properties(UPOWER).get("OnBattery"))
        return reply.body[0][1]


    def inhibit():
        # A new inhibit before letting the old one go, so there's no gap.
        # Renewed every minute: a restarted cosmic-idle forgets old ones.
        global cookie
        msg = new_method_call(SAVER, "Inhibit", "ss",
                              ("awake-on-ac", "On the charger"))
        new = session.send_and_get_reply(msg).body[0]
        release()
        cookie = new


    def release():
        global cookie
        if cookie is not None:
            msg = new_method_call(SAVER, "UnInhibit", "u", (cookie,))
            session.send_and_get_reply(msg)
            cookie = None


    rule = MatchRule(type="signal", sender="org.freedesktop.UPower",
                     path="/org/freedesktop/UPower",
                     interface="org.freedesktop.DBus.Properties",
                     member="PropertiesChanged")
    Proxy(message_bus, system).AddMatch(rule)
    with system.filter(rule) as changes:
        while True:
            if on_battery():
                if cookie is not None:
                    print("on battery: COSMIC's idle timers apply", flush=True)
                release()
            else:
                if cookie is None:
                    print("on the charger: staying awake", flush=True)
                inhibit()
            try:
                system.recv_until_filtered(changes, timeout=60)
            except TimeoutError:
                pass
  '';
in
lib.mkIf osConfig.services.cosmic.enable {
  systemd.user.services.awake-on-ac = {
    Unit = {
      Description = "No sleep, screen-off or lock on idle while on the charger";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${awake}";
      # Also when cosmic-idle isn't up yet at login (the Inhibit call fails)
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
