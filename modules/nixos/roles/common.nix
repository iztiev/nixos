# Every host: desktops, laptops and servers. Desktop-only parts are in
# desktop.nix; host-specific ones (hardware, hostname, stateVersion) in hosts/.
{ config, pkgs, lib, inputs, ... }:
{
  # ── Nix Settings ──
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ (import ../../../overlays/default.nix { inherit inputs; }) ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # numtide's binary cache: prebuilt llm-agents packages (flake.nix), so
  # e.g. ccusage isn't compiled locally. Key from their README.
  nix.settings.extra-substituters = [ "https://cache.numtide.com" ];
  nix.settings.extra-trusted-public-keys = [
    "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
  ];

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
  users.users.iztiev.openssh.authorizedKeys.keys = [
    # Replace with the public key of each machine you connect FROM:
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIG/GmkPGMDAeqQngxfc0VHFSoicM5wjX50MUJ1FC+10M thea"
  ];

  # ── System Packages ──
  environment.systemPackages = with pkgs; [
    vim
    git
    wget
    curl
    gnumake
    openssl
  ];
}
