# gaia: MacBook Pro 16" 2019 (MacBookPro16,1: i9-9980HK, 32 GB, Apple T2),
# headless container server (rootless Podman). roles.homeServer: no GUI,
# always on, lid closed. Wired Ethernet through a USB-C adapter.
#
# Disk: NixOS only, macOS removed (disko.nix).
{ config, pkgs, lib, inputs, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
    inputs.nixos-hardware.nixosModules.apple-t2
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  networking.hostName = "gaia";

  # pi, with thea's model server as a provider
  home-manager.users.iztiev.imports = [ ../../modules/home-manager/ai/pi.nix ];

  # ── T2 support (nixos-hardware apple-t2) ──
  # t2linux kernel: keyboard, trackpad, NVMe, fans, battery behind the T2.
  # Built from nixpkgs-stable instead of the system's nixpkgs: that exact build
  # is in the t2linux binary cache (below), so it's downloaded, not compiled
  # (checked 2026-12-18). With the system's nixpkgs every nixpkgs update would
  # recompile it here (~1 hour).
  boot.kernelPackages = lib.mkForce (
    let spkgs = inputs.nixpkgs-stable.legacyPackages.x86_64-linux; in
    spkgs.linuxPackagesFor (spkgs.callPackage "${inputs.nixos-hardware}/apple/t2/pkgs/linux-t2" { })
  );
  nix.settings.extra-substituters = [ "https://cache.soopy.moe" ];
  nix.settings.extra-trusted-public-keys = [
    "cache.soopy.moe-1:0RZVsQeR+GOh0VQI9rvnHz55nVXkFardDqfm4+afjPo="
  ];

  # Intel iGPU only (apple-gmux switches the panel to it at boot). The AMD
  # Radeon 5500M stays driven by amdgpu, which powers it down when idle.
  hardware.apple-t2.enableIGPU = true;
  # Console on the iGPU's framebuffer. The firmware's one (simpledrm, fb0) is
  # on the AMD GPU; i915 comes up as fb1, and when amdgpu takes fb0 away the
  # console falls back to a dummy device: a lit, black screen. map:1 puts
  # every console on fb1, so it appears as soon as i915 loads.
  boot.kernelParams = [ "fbcon=map:1" ];
  # Wi-Fi/Bluetooth firmware (downloaded from a macOS recovery image): not
  # needed, gaia is on Ethernet.
  hardware.apple-t2.firmware.enable = false;
  hardware.enableRedistributableFirmware = true;   # i915 GuC/HuC, amdgpu

  # Boot loader, no sleep, lid ignored, screen blanking: roles/home-server.nix
  roles.homeServer.enable = true;
  roles.developer.enable = true;  # work Nexus: pip, npm, Docker registry
  services.seafile-sync.folders = [ "Documents" ];  # shared via Seafile (freya); no Music on a server

  # ── Always on ──
  # Always on the charger: hold the battery at 80% (the t2linux kernel's
  # charge limiter). Check: cat /sys/class/power_supply/*/charge_control_end_threshold
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{type}=="Battery", ATTR{charge_control_end_threshold}="80"
  '';

  # ── Network ──
  # Static, as under Ubuntu: 192.168.100.100 behind the 192.168.100.1 router.
  # Any wired interface (the USB-C adapter's name follows its MAC address).
  networking.useDHCP = false;
  networking.useNetworkd = true;
  # Not the T2 chip's internal link (cdc_ncm, "Apple T2 Controller", the same
  # MAC on every T2 Mac): it's named en* too, and with the address and a
  # default route on it, part of the traffic went in there and was lost.
  systemd.network.networks."05-t2-controller" = {
    matchConfig.PermanentMACAddress = "ac:de:48:00:11:22";
    linkConfig.Unmanaged = true;
  };
  systemd.network.networks."10-wired" = {
    matchConfig.Name = "en*";
    address = [ "192.168.100.100/24" ];
    gateway = [ "192.168.100.1" ];
    dns = [ "192.168.100.1" "1.1.1.1" ];
    linkConfig.RequiredForOnline = "routable";
  };

  # ── Containers ──
  # Rootless Podman, as iztiev (modules/nixos/services/podman.nix). Linger
  # starts iztiev's user services at boot instead of at first login, among
  # them podman-restart, which brings back containers with restart: always /
  # unless-stopped. Published ports go through the NixOS firewall (rootless
  # containers don't bypass it): open them in networking.firewall.allowedTCPPorts.
  services.podman-custom.enable = true;
  users.users.iztiev.linger = true;

  # ── WoW server (modules/nixos/services/azeroth-server.nix) ──
  # Installed by hand after a rebuild: azeroth setup, in tmux
  services.azeroth-server = {
    enable = true;
    address = "192.168.100.100";   # played from Windows, which is not in the mesh VPN
    characters = [
      "iztiev" "izzy" "izzysh" "izzyw" "izzyp" "izzydk" "izzydr" "izzyh" "izzypa" "izzyr"
    ];
    # About 150 bots per faction for every ten levels or so; the module's
    # default is 500. The rest follows the count.
    settings = {
      MAX_RANDOM_BOTS = "3000";
      AHBOT_GUIDS = "3502";             # the character "Auctioneer" lists and buys in the auction house
      AHBOT_MAX_ITEMS = "8000";         # per house; the project's 25000 is for items of all expansions
      # The bots' chat, in Russian: Ollama on rhea, through the tunnel in hosts/rhea/wow-chat.nix.
      # Quoted, for bash; the prompt has no " $ ` \ | or &, which setup.sh would trip over.
      CHATTER_ENABLE = "1";
      CHATTER_MODEL = "gemma4:12b-it-qat";
      CHATTER_MAX_CONCURRENT = "1";     # as OLLAMA_NUM_PARALLEL there
      CHATTER_SYSTEM_PROMPT = "\"${lib.replaceStrings [ "\n" ] [ " " ] (lib.trim
        (builtins.readFile ../../modules/nixos/services/azeroth/chat-prompt-ru.txt))}\"";
      CHATTER_STYLE_EXAMPLES_FILE = "/azerothcore/modules/mod-playerbot-chatter/data/style-examples-ru.txt";
      CHATTER_REPLY_MAXLEN = "400";     # bytes: about 200 Russian letters
      CHATTER_AMBIENT_MAX_PER_MIN = "4";
      MAP_UPDATE_THREADS = "6";         # of the container's 8 cores
      DB_BUFFER_POOL_SIZE = "4G";
      DB_BUFFER_POOL_INSTANCES = "4";
    };
  };

  # rhea's tunnel puts its Ollama on this machine's LAN address, where the server's containers
  # reach it as host.docker.internal. The firewall keeps the LAN out: don't open 11434.
  services.openssh.settings = {
    GatewayPorts = "clientspecified";
    ClientAliveInterval = 30;   # a dead tunnel frees the port after 90 s
    ClientAliveCountMax = 3;
  };

  # Login and world, for the home network. Not forwarded on the router.
  networking.firewall.allowedTCPPorts = [ 3724 8085 ];

  # ── Mesh VPN (modules/nixos/services/tailnet.nix): gaia.ts.iztiev.dev ──
  # A server: reaches the other servers, and iztiev's machines reach it
  services.tailnet = {
    enable = true;
    tags = [ "tag:server" ];
  };

  system.stateVersion = "27.05";
}
