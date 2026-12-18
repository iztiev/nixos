# rhea: the desktop. AMD CPU, NVIDIA RTX 4080 Super, Windows on a second SSD.
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";

  # ── Nix Settings ──
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [
    "electron-39.8.10"
  ];
  nixpkgs.overlays = [ (import ../../overlays/default.nix { inherit inputs; system = "x86_64-linux"; }) ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # ── Hardware & features (modules/nixos, all off by default) ──
  hardware.nvidia-custom.enable = true;
  boot.secure-boot.enable = true;          # Lanzaboote; replaces systemd-boot below
  services.printer-scanner.enable = true;
  secrets.personal.enable = true;

  # ── Never sleep ──
  # No suspend or hibernate at all, including COSMIC's idle suspend
  # (modules/nixos/never-sleep.nix). The screen still turns off when idle.
  services.never-sleep.enable = true;

  # ── Boot ──
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 20;
  boot.loader.systemd-boot.editor = true;

  # Large NVMEs support
  boot.kernelParams = [ "amd_iommu=off" ];

  # Use latest kernel
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # No disk swap: RAM compression (zram) instead
  swapDevices = lib.mkForce [];
  zramSwap.enable = true;

  # Weekly TRIM for the NVMe SSDs
  services.fstrim.enable = true;

  # AMD CPU
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;

  # ── Proxy ──
  # VLESS + Reality. SOCKS on 127.0.0.1:10808, HTTP on 127.0.0.1:10809.
  services.xray-custom.enable = true;

  # ── Networking ──
  networking.hostName = "rhea";
  networking.networkmanager.enable = true;
  # Primary uplink is WiFi (5 GHz) on the onboard RTL8922AE (rtw89 driver,
  # firmware from linux-firmware via hardware.enableRedistributableFirmware).
  networking.networkmanager.wifi.backend = "iwd";  # Use iwd backend
  networking.wireless.enable = false;  # Disable wpa_supplicant
  # Kazakhstan regulatory domain: unlocks the correct 5 GHz channels / tx power
  # instead of the conservative "world" (00) domain before an AP is seen.
  # (cfg80211 ieee80211_regdom=KZ is set in boot.extraModprobeConfig below.)
  hardware.wirelessRegulatoryDatabase = true;

  # ── Tailscale ──
  services.tailscale.enable = true;

  # ── Docker ──
  services.docker-custom = {
    enable = true;
    useNvidiaGpu = true;
  };

  # ── Locale & Time ──
  time.timeZone = "Asia/Almaty";
  time.hardwareClockInLocalTime = true; # Windows dual-boot: keep RTC in local time
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.supportedLocales = [ "en_US.UTF-8/UTF-8" "de_DE.UTF-8/UTF-8" "ru_RU.UTF-8/UTF-8" ];
  i18n.extraLocaleSettings.LC_TIME = "de_DE.UTF-8";    # DD.MM.YYYY date format, 24-hour clock
  i18n.extraLocaleSettings.LC_NUMERIC = "ru_RU.UTF-8"; # 1 234 567,89 number format
  i18n.extraLocaleSettings.LC_PAPER = "de_DE.UTF-8";   # A4 paper format

  # ── Audio (PipeWire — required for Wayland screen sharing) ──
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  boot.extraModprobeConfig = ''
    # RTL8922AE (rtw89) firmware drops the link in power-save at strong signal
    # (iwd: "Deauthentication event, reason: 4, from_ap: false"), then WPA3 PMF
    # comeback (assoc status 30) makes the instant reconnect fail.
    options rtw89_core disable_ps_mode=Y

    # Kazakhstan regulatory domain for 5 GHz channels / tx power
    options cfg80211 ieee80211_regdom=KZ
    # If drops persist, also disable PCIe ASPM on the wifi card:
    # options rtw89_pci disable_aspm_l1=Y disable_aspm_l1ss=Y
  '';

  # ── Electron/Chromium Wayland support ──
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # ── Desktop Environment ──
  # Enable exactly one. Everything KDE-related (system and home-manager) is
  # gated on services.kde.enable; COSMIC on services.cosmic.enable.
  services.kde.enable = false;
  services.cosmic.enable = true;

  # ── MTP (Meta Quest, Android file transfer) ──
  services.gvfs.enable = true;

  # ── Steam ──
  services.steam.enable = true;
  services.steam.protonGE = true;

  # ── Flatpak ──
  services.flatpak.enable = false;

  # ── WoeUSB ──
  programs.woeusb.enable = true;

  programs.nix-ld.enable = true;

  # ── NCALayer ──
  programs.ncalayer = {
    enable = true;
    installCerts = true;
  };

  # ── Sops Configuration ──
  sops.secrets.iztiev-password.neededForUsers = true;

  # Copy sops age key to ~/.config/sops/age, so the sops CLI works as iztiev
  systemd.services.copy-sops-key-to-user = {
    description = "Copy sops age key to iztiev user directory";
    wantedBy = [ "multi-user.target" ];
    after = [ "local-fs.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      USER_SOPS_DIR="/home/iztiev/.config/sops/age"
      USER_KEY_FILE="$USER_SOPS_DIR/keys.txt"
      SYSTEM_KEY_FILE="/var/lib/sops-nix/key.txt"

      if [ -f "$SYSTEM_KEY_FILE" ]; then
        # Create every level as iztiev: a plain `mkdir -p` would leave
        # ~/.config owned by root on a fresh install and break Home Manager.
        install -d -o iztiev -g users -m 0755 /home/iztiev/.config
        install -d -o iztiev -g users -m 0700 /home/iztiev/.config/sops "$USER_SOPS_DIR"
        install -o iztiev -g users -m 0600 "$SYSTEM_KEY_FILE" "$USER_KEY_FILE"

        echo "Sops key copied to user directory"
      else
        echo "Warning: System sops key not found at $SYSTEM_KEY_FILE"
      fi
    '';
  };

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

  # ── SSH (local network access) ──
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

    # "Stop NCALayer" in the app launcher. NCALayer's only quit option is in its
    # tray icon menu, which isn't always available (no tray, or a tray-less session).
    #
    # Under COSMIC it also restarts the X11 tray bridge (home-manager/cosmic/tray.nix):
    # COSMIC's tray keeps an X11 app's icon after the app exits, until the bridge
    # restarts. Other X11 tray apps re-dock with the new bridge on their own.
    # Limits: the tray drops only one icon per bridge restart, so this is reliable
    # while NCALayer is the only X11 tray app. Quitting from NCALayer's own tray
    # menu still leaves a stale icon; that one stays until the next login.
    (pkgs.makeDesktopItem {
      name = "ncalayer-stop";
      desktopName = "Stop NCALayer";
      comment = "Quit the running NCALayer";
      icon = "ncalayer";
      categories = [ "Utility" ];
      exec = toString (pkgs.writeShellScript "ncalayer-stop" ''
        # [n] keeps the pattern from matching this script's own command line.
        pattern='[n]calayer\.jar'
        if ${pkgs.procps}/bin/pkill -f "$pattern"; then
          # Wait (up to 5 s) for it to exit, so its icon is gone before the restart.
          for _ in $(seq 50); do
            ${pkgs.procps}/bin/pgrep -f "$pattern" >/dev/null || break
            sleep 0.1
          done
          msg="NCALayer stopped"
        else
          msg="NCALayer is not running"
        fi
        # try-restart: only if the bridge is running (COSMIC); no-op under KDE.
        systemctl --user try-restart xembedsniproxy.service 2>/dev/null || true
        ${pkgs.libnotify}/bin/notify-send -a NCALayer -i ncalayer "$msg"
      '');
    })
  ];

  system.stateVersion = "25.11";
}
