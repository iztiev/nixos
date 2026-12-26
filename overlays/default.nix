{ inputs }:
final: prev:
  let
    customPkgs = import ../pkgs { pkgs = prev; };
    stable = inputs.nixpkgs-stable.legacyPackages.${prev.stdenv.hostPlatform.system};
  in
  customPkgs // {
    #bitwarden-desktop = stable.bitwarden-desktop; # example how to use package from stable channel

    # Unit tests need CARGO_BIN_EXE_cosmic-ctl, which Cargo doesn't set for
    # them; drop this once nixpkgs fixes the package.
    cosmic-ext-ctl = prev.cosmic-ext-ctl.overrideAttrs { doCheck = false; };
  }
