# Every host: desktops, laptops and servers. Desktop-only parts are in
# desktop.nix; host-specific ones (hardware, hostname, stateVersion) in hosts/.
{ config, pkgs, lib, inputs, ... }:
{
  # ── Nix Settings ──
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ (import ../../../overlays/default.nix { inherit inputs; }) ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # wheel (iztiev) may pass extra binary caches to builds, e.g. scripts/install.sh
  # with a host's own caches. No new power: wheel can sudo anyway.
  nix.settings.trusted-users = [ "root" "@wheel" ];

  # numtide's binary cache: prebuilt llm-agents packages (flake.nix), so
  # e.g. ccusage isn't compiled locally. Key from their README.
  nix.settings.extra-substituters = [ "https://cache.numtide.com" ];
  nix.settings.extra-trusted-public-keys = [
    "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
  ];

  # ── Store cleanup ──
  # Weekly: delete system generations older than 30 days and the packages only
  # they use (the running generation always stays), then hard-link identical
  # files. Persistent: a run missed while off or asleep happens at next boot.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
    persistent = true;
  };
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };
  # Boot menu entries for GRUB hosts (the Hetzner servers); systemd-boot hosts
  # set theirs in desktop.nix and hosts/gaia
  boot.loader.grub.configurationLimit = lib.mkDefault 10;

  # ── Memory & disks ──
  # No disk swap: RAM compression (zram) instead
  swapDevices = lib.mkForce [];
  zramSwap.enable = true;

  # Weekly TRIM for SSDs
  services.fstrim.enable = true;

  # ── Locale & Time ──
  time.timeZone = "Asia/Almaty";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.supportedLocales = [ "en_US.UTF-8/UTF-8" "de_DE.UTF-8/UTF-8" "ru_RU.UTF-8/UTF-8" ];
  i18n.extraLocaleSettings.LC_TIME = "de_DE.UTF-8";    # DD.MM.YYYY date format, 24-hour clock
  i18n.extraLocaleSettings.LC_NUMERIC = "ru_RU.UTF-8"; # 1 234 567,89 number format
  i18n.extraLocaleSettings.LC_PAPER = "de_DE.UTF-8";   # A4 paper format

  # ── Sops Configuration ──
  sops.secrets.iztiev-password.neededForUsers = true;

  users.mutableUsers = false;

  # ── Users ──
  users.users.iztiev = {
    isNormalUser = true;
    hashedPasswordFile = config.sops.secrets.iztiev-password.path;
    extraGroups = [ "networkmanager" "wheel" "input" "video" ];
  };

  # ~/nixos belongs to iztiev. The installer copies it in as root, and
  # `sudo nixos-rebuild` can leave root-owned files in it (e.g. flake.lock).
  # Runs at every activation: during nixos-install, at boot and on switch.
  # (A tmpfiles Z rule can't do this: it refuses a root-owned dir inside a
  # user-owned one as an "unsafe path transition".) find doesn't follow
  # symlinks and chown -h changes links themselves, so nothing outside moves.
  system.activationScripts.nixosRepoOwner = {
    deps = [ "users" ];
    text = ''
      if [ -d /home/iztiev/nixos ]; then
        ${pkgs.findutils}/bin/find /home/iztiev/nixos \
          \( ! -user iztiev -o ! -group users \) \
          -exec ${pkgs.coreutils}/bin/chown -h iztiev:users {} +
      fi
    '';
  };

  # ── SSH ──
  services.openssh = {
    enable = true;
    # openFirewall defaults to true, so port 22 is opened automatically.
    settings = {
      PasswordAuthentication = false;   # key-based auth only
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  # Every machine's own login key (keys/users/<host>.pub; the private half is
  # in secrets/hosts/<host>.yaml, see sops.nix), so the machines reach each other.
  # Servers like gaia get no key there: they shouldn't log into workstations.
  users.users.iztiev.openssh.authorizedKeys.keyFiles =
    lib.mapAttrsToList (name: _: ../../../keys/users + "/${name}")
      (lib.filterAttrs (name: _: lib.hasSuffix ".pub" name) (builtins.readDir ../../../keys/users));

  # Every machine's SSH host key (keys/hosts/<host>.pub), so `ssh thea` trusts
  # it without asking, and a changed host key is a real warning. Also under
  # its mesh name (<host>.ts.iztiev.dev, services/tailnet.nix).
  programs.ssh.knownHosts = lib.mapAttrs'
    (name: _: let host = lib.removeSuffix ".pub" name; in lib.nameValuePair host {
      extraHostNames = [ "${host}.ts.iztiev.dev" ];
      publicKeyFile = ../../../keys/hosts + "/${name}";
    })
    (lib.filterAttrs (name: _: lib.hasSuffix ".pub" name) (builtins.readDir ../../../keys/hosts))
    // {
      # GitHub's published host key, pinned
      "github.com".publicKey =
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
    };

  # ── Git identity ──
  # Every machine commits as me: name and email from the sops template
  # gitconfig-identity (services/sops.nix), in /etc/gitconfig, so it also
  # works on minimal servers (no Home Manager) and for sudo git.
  programs.git = {
    enable = true;
    config.include.path = config.sops.templates."gitconfig-identity".path;
  };

  # ── GitHub ──
  # Every machine reaches GitHub with the GitHub key (services/sops.nix), also
  # without Home Manager (host key pinned in knownHosts above).
  programs.ssh.extraConfig = ''
    Host github.com
      IdentityFile ${config.sops.secrets."private_keys/id_github".path}
  '';

  # ── Terminals ──
  # Terminal descriptions (terminfo) for every common terminal, so a session
  # over SSH from Kitty (TERM=xterm-kitty) works on any machine: tmux
  # (multiclaude) refused to start without it.
  environment.enableAllTerminfo = true;

  # ── System Packages ──
  environment.systemPackages = with pkgs; [
    vim
    curl
  ] ++ lib.optionals (!config.roles.minimal.enable) [
    git
    wget
    gnumake
    openssl
  ];
}
