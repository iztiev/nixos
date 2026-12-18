# Graphical machines: desktops and laptops (not servers).
{ config, pkgs, lib, ... }:

with lib;

{
  options.roles.desktop.enable =
    mkEnableOption "the graphical workstation role (desktops and laptops)";

  # Machines with a battery: the battery applet in the COSMIC panel
  # (home-manager/cosmic/panels.nix).
  options.roles.laptop.enable = mkEnableOption "laptop parts (battery applet)";

  config = mkIf config.roles.desktop.enable {
    nixpkgs.config.permittedInsecurePackages = [
      "electron-39.8.10"
    ];

    # Personal secrets (emails, Nexus, SSH private keys) live on workstations.
    secrets.personal.enable = mkDefault true;

    # ── Boot ──
    # Plain systemd-boot. rhea switches to Lanzaboote (boot.secure-boot.enable).
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.systemd-boot.enable = true;
    boot.loader.systemd-boot.configurationLimit = 20;
    boot.loader.systemd-boot.editor = true;

    # Latest kernel; a host with a patched kernel (e.g. a T2 Mac) overrides it.
    boot.kernelPackages = mkDefault pkgs.linuxPackages_latest;

    # ── Proxy ──
    # VLESS + Reality. SOCKS on 127.0.0.1:10808, HTTP on 127.0.0.1:10809.
    services.xray-custom.enable = mkDefault true;

    # ── Networking ──
    networking.networkmanager.enable = true;
    networking.networkmanager.wifi.backend = "iwd";  # Use iwd backend
    networking.wireless.enable = false;  # Disable wpa_supplicant

    # ── Audio (PipeWire — required for Wayland screen sharing) ──
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    # ── Fonts ──
    # What "sans-serif", "serif" and "monospace" mean system-wide (web pages,
    # apps that don't pick a font). Without this everything falls back to DejaVu.
    # Source Sans 3 and Source Serif 4 cover Latin and Cyrillic (incl. Kazakh); Noto
    # fills in the rest (CJK, Arabic, ...) and emoji. Izosevka comes from its
    # own flake input.
    fonts.packages = with pkgs; [
      source-sans
      source-serif
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
    ];
    fonts.fontconfig.defaultFonts = {
      sansSerif = [ "Source Sans 3" "Noto Sans" "Noto Sans CJK SC" ];
      serif = [ "Source Serif 4" "Noto Serif" "Noto Serif CJK SC" ];
      monospace = [ "Izosevka" "Noto Sans Mono" ];
      emoji = [ "Noto Color Emoji" ];
    };

    # ── Electron/Chromium Wayland support ──
    environment.sessionVariables.NIXOS_OZONE_WL = "1";

    # ── MTP (Meta Quest, Android file transfer) ──
    services.gvfs.enable = true;

    programs.nix-ld.enable = true;

    # ── NCALayer ──
    # x86_64 only: it ships its own amd64 Java runtime.
    programs.ncalayer = mkIf pkgs.stdenv.hostPlatform.isx86_64 {
      enable = true;
      installCerts = true;
    };

    environment.systemPackages = optionals config.programs.ncalayer.enable [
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
  };
}
