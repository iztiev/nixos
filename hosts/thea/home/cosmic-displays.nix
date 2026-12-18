{ config, lib, pkgs, osConfig, ... }:

let
  # Built-in 16" OLED (2880x1800) at 125%, the scale used under Windows; COSMIC
  # would otherwise pick its own (probably 200%). A second screen comes later.
  #
  # COSMIC only applies a saved layout whose monitors match exactly: connector,
  # make and model as cosmic-comp reads them, and the mode. Until `panel` holds
  # the real values this module does nothing, so it can't overwrite a scale set
  # by hand. To fill it in, on thea after the first login:
  #   1. COSMIC Settings → Displays: set 125%
  #   2. cat ~/.local/state/cosmic-comp/outputs.ron
  #   3. copy connector, make, model and mode (size and refresh) from there
  panel = null;
  # panel = {
  #   connector = "eDP-1";
  #   make = "…";
  #   model = "…";
  #   width = 2880; height = 1800;
  #   refresh = 120000;   # millihertz, as in outputs.ron: Some(120000)
  # };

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

lib.mkIf (osConfig.services.cosmic.enable && panel != null) {
  # As on rhea: a regular file (Settings can still save changes), rewritten at
  # every activation, including at boot before login.
  home.activation.cosmicOutputs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m 644 ${outputsRon panel} "${config.xdg.stateHome}/cosmic-comp/outputs.ron"
  '';
}
