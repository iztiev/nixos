{ config, lib, osConfig, ... }:
let
  # sops-nix (system level) keeps secrets in /run/secrets, owned by iztiev.
  # Home Manager links them into $HOME, so every directory on the way
  # (~/.ssh, ~/.config/pip) is created by iztiev, never by root.
  # force: replaces the links sops-nix itself used to put at these paths.
  link = path: { source = config.lib.file.mkOutOfStoreSymlink path; force = true; };
  secret = name: link osConfig.sops.secrets.${name}.path;
  template = name: link osConfig.sops.templates.${name}.path;
in
# Only where the host decrypts the personal secrets (modules/nixos/services/sops.nix).
lib.mkIf osConfig.secrets.personal.enable {
  home.file = {
    ".ssh/id_dilcher" = secret "private_keys/id_dilcher";
    ".ssh/id_github" = secret "private_keys/id_github";
    ".ssh/id_hetzner" = secret "private_keys/id_hetzner";
    ".ssh/id_iztiev" = secret "private_keys/id_iztiev";
    ".ssh/id_megahost" = secret "private_keys/id_megahost";

    ".netrc" = template "netrc";
    ".npmrc" = template "npmrc";
    ".config/pip/pip.conf" = template "pip-conf";
  };
}
