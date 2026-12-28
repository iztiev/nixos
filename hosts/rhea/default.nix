# rhea: the desktop. AMD CPU, NVIDIA RTX 4080 Super, Windows on a second SSD.
# Shared settings come from modules/nixos/roles (common for every host,
# desktop for graphical ones); this file only holds what is rhea's own.
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "rhea";

  roles.desktop.enable = true;
  roles.developer.enable = true;  # work Nexus: pip, npm, Docker registry
  services.seafile-sync.folders = [ "Documents" "Music" ];  # shared via Seafile (freya)

  # Home Manager parts that only fit rhea: its two monitors' layout, no
  # screen-off (so no auto-lock) on idle, and pi with thea's model server.
  home-manager.users.iztiev.imports = [
    ./home/cosmic-displays.nix
    ./home/cosmic-idle.nix
    ./home/kde-displays.nix
    ../../modules/home-manager/ai/pi.nix
  ];

  # ── Hardware & features (modules/nixos, all off by default) ──
  hardware.nvidia-custom.enable = true;
  boot.secure-boot.enable = true;          # Lanzaboote; replaces systemd-boot
  services.printer-scanner.enable = true;

  # ── Never sleep ──
  # No suspend or hibernate at all, including COSMIC's idle suspend
  # (modules/nixos/hardware/never-sleep.nix). Screen-off (and so auto-lock) is off too: home/cosmic-idle.nix.
  services.never-sleep.enable = true;

  # ── Desktop Environment ──
  # Enable exactly one. Everything KDE-related (system and home-manager) is
  # gated on services.kde.enable; COSMIC on services.cosmic.enable.
  services.kde.enable = false;
  services.cosmic.enable = true;

  # ── Boot ──
  # Large NVMEs support
  boot.kernelParams = [ "amd_iommu=off" ];

  # AMD CPU
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;

  # Windows dual-boot: keep RTC in local time
  time.hardwareClockInLocalTime = true;

  # ── WiFi ──
  # Primary uplink is WiFi (5 GHz) on the onboard RTL8922AE (rtw89 driver,
  # firmware from linux-firmware via hardware.enableRedistributableFirmware).
  # Kazakhstan regulatory domain: unlocks the correct 5 GHz channels / tx power
  # instead of the conservative "world" (00) domain before an AP is seen.
  # (cfg80211 ieee80211_regdom=KZ is set in boot.extraModprobeConfig below.)
  hardware.wirelessRegulatoryDatabase = true;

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

  # ── Containers (rootless Podman, `docker` works too) ──
  services.podman-custom = {
    enable = true;
    useNvidiaGpu = true;
  };

  # Containers of the WoW server outlive a logout: without linger the user
  # manager would take them down with it, unsaved.
  users.users.iztiev.linger = true;

  # ── WoW server (modules/nixos/services/azeroth-server.nix) ──
  # Installed by hand after a rebuild: azeroth setup, in tmux (see README.md)
  services.azeroth-server = {
    enable = true;
    address = "127.0.0.1";   # played on this machine only; nothing is opened in the firewall
    characters = [
      "iztiev" "izzy" "izzysh" "izzyw" "izzyp" "izzydk" "izzydr" "izzyh" "izzypa" "izzyr"
    ];
    # Half of the 7800X3D: cores 4-7 with their second threads. The other four
    # stay free for the game and the desktop. With 3000 bots the world server
    # took 2.4 cores on average and 6.7 GB at most.
    cpuset = "4-7,12-15";
    memory.world = "10g";
    memory.database = "4g";
    # About 100 bots per faction for every ten levels or so; the module's
    # default is 500. The rest follows the count.
    settings = {
      MAX_RANDOM_BOTS = "2000";
      # The auction house bot needs a character to trade as. Once there is one,
      # its guid (acore_characters.characters) goes here, then azeroth setup:
      # AHBOT_GUIDS = "";
      AHBOT_MAX_ITEMS = "8000";         # per house; the project's 25000 is for items of all expansions
    };
  };

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): rhea.ts.iztiev.dev ──
  services.tailnet.enable = true;

  # ── Steam ──
  services.steam.enable = true;
  services.steam.protonGE = true;

  # ── Flatpak ──
  services.flatpak.enable = false;

  # ── WoeUSB ──
  programs.woeusb.enable = true;

  system.stateVersion = "25.11";
}
