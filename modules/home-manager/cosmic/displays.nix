{ config, lib, pkgs, osConfig, ... }:

let
  # COSMIC defaults any 4K display to at least 200% (scale_from_dpi in
  # cosmic-comp), and there is no setting to change that. It only keeps a scale
  # it finds in its saved layout, so the layout is declared here instead.
  #
  # The layout is keyed on exact connector names, and both monitors are the same
  # model, so the connector is the only thing that tells them apart. They sit on
  # the NVIDIA card's 2nd and 3rd ports, but connectors are numbered across both
  # GPUs in driver load order, and amdgpu and nvidia load in parallel: NVIDIA
  # first gives DP-2/DP-3, AMD first gives DP-5/DP-6. Declare both.
  monitor = connector:
    ''(connector: "${connector}", make: "Samsung Electric Company", model: "LS32D70xE")'';

  # 100%, native 4K@60. Left is the X11 primary, as in KDE (priority 1).
  output = { x, primary }: ''
    (
        mode: ((3840, 2160), Some(59997)),
        vrr: r#true,
        scale: 1.0,
        transform: Normal,
        position: (${toString x}, 0),
        enabled: r#true,
        xwayland_primary: ${lib.boolToString primary},
    )'';

  layout = left: right: ''
    [
        ${monitor left},
        ${monitor right},
    ]: [
        ${output { x = 0; primary = true; }},
        ${output { x = 3840; primary = false; }},
    ],'';

  outputsRon = pkgs.writeText "cosmic-outputs.ron" ''
    (
        config: {
            ${layout "DP-2" "DP-3"}
            ${layout "DP-5" "DP-6"}
        },
    )
  '';
in

lib.mkIf osConfig.services.cosmic.enable {
  # Written as a regular file, not a store symlink, so cosmic-comp can still save
  # changes made in Settings. Activation also runs at every boot, before login
  # (home-manager-iztiev.service is ordered before systemd-user-sessions), so
  # this layout is back in place before the compositor reads it each session.
  home.activation.cosmicOutputs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m 644 ${outputsRon} "${config.xdg.stateHome}/cosmic-comp/outputs.ron"
  '';
}
