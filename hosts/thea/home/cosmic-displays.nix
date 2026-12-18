{ config, lib, pkgs, osConfig, ... }:

let
  # Built-in 16" OLED (2880x1800) at 125% (the scale used under Windows) and
  # 60 Hz; COSMIC would otherwise pick its own (probably 200%). A second screen
  # comes later.
  #
  # COSMIC only applies a saved layout whose monitors match exactly: connector,
  # make and model as cosmic-comp reads them (the model really ends in a space),
  # and the mode. Values from ~/.local/state/cosmic-comp/outputs.ron on thea.
  panel = {
    connector = "eDP-1";
    make = "Samsung Display Corp.";
    model = "ATNA60HR07-0 ";
    width = 2880; height = 1800;
    # 60 Hz instead of the panel's 120 Hz, to save power. Millihertz, as in
    # outputs.ron (the panel offers 120000 and 60000).
    refresh = 60000;
  };

  outputsRon = p: pkgs.writeText "cosmic-outputs.ron" ''
    (
        config: {
            [
                (connector: "${p.connector}", make: "${p.make}", model: "${p.model}"),
            ]: [
                (
                    mode: ((${toString p.width}, ${toString p.height}), Some(${toString p.refresh})),
                    vrr: r#false,
                    scale: 1.25,
                    transform: Normal,
                    position: (0, 0),
                    enabled: r#true,
                    xwayland_primary: true,
                ),
            ],
        },
    )
  '';
in

lib.mkIf (osConfig.services.cosmic.enable ) {
  # As on rhea: a regular file (Settings can still save changes), rewritten at
  # every activation, including at boot before login.
  home.activation.cosmicOutputs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m 644 ${outputsRon panel} "${config.xdg.stateHome}/cosmic-comp/outputs.ron"
  '';
}
