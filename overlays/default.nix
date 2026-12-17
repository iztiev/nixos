{ inputs, system }:
final: prev:
  let
    customPkgs = import ../pkgs { pkgs = prev; };
    stable = inputs.nixpkgs-stable.legacyPackages.${system};
  in
  customPkgs // {
    #bitwarden-desktop = stable.bitwarden-desktop; # example how to use package from stable channel

    # COSMIC's tray drops an item only when the D-Bus connection that registered
    # it leaves, not when the item's own name does. xembedsniproxy registers each
    # X11 tray icon (e.g. NCALayer) from its main connection, so a closed app's
    # icon stayed in the panel until the proxy restarted. Rebuilt from source.
    cosmic-applets = prev.cosmic-applets.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./cosmic-applets-sni-item-owner.patch ];
    });
  }
