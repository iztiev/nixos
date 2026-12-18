{ config, pkgs, lib, inputs, osConfig, ... }:
{
  imports = [
    ../modules/home-manager
  ];

  home.username = "iztiev";
  home.homeDirectory = "/home/iztiev";

  # ── Environment Variables ──
  home.sessionVariables = {
    # EDITOR = "nano";
    # VISUAL = "code";
    # Fix cursor size in XWayland apps
    XCURSOR_SIZE = "24";  # Standard cursor size (24 or 32 typical)
    # Disable SSH agent to prevent key caching
    SSH_AUTH_SOCK = "";
  };

  # ── Directory Structure ──
  # Ensure Projects directory structure exists
  home.file."Projects/github/.keep".text = "";
  home.file."Projects/local/.keep".text = "";

  # ── SSH Public Keys ──
  # Note: All SSH public keys use sops secrets for email addresses
  # They are created via activation scripts below

  # ── User Packages ──
  # Filtered by platform: x86-only apps (Slack, Discord, ...) are skipped on
  # ARM machines instead of failing the whole build.
  # GUI apps only on workstations (roles.desktop), not on servers like gaia.
  home.packages = lib.filter (lib.meta.availableOn pkgs.stdenv.hostPlatform) (with pkgs; [
    # Utilities
    htop
    ripgrep
    fd
    unzip
    jq

    # networking
    traceroute
    dnsutils
  ] ++ lib.optionals osConfig.roles.desktop.enable [
    # Internet (Chromium: modules/home-manager/chromium)
    qbittorrent
    postman
    keystore-explorer
    bitwarden-desktop
    # Slack: modules/home-manager/slack
    telegram-desktop
    discord
    filezilla

    # Ofiice
    # Qt build pulls in KDE Frameworks integration: only with KDE
    (if osConfig.services.kde.enable then libreoffice-qt else libreoffice)

    # Sound
    sox

    # Media
    yt-dlp
  ]);

  # ── Shell ──
  programs.bash = {
    enable = true;
    enableCompletion = true;
    shellAliases = {
      # No #name: nixos-rebuild picks the config named after this machine's hostname.
      # --sudo: evaluate and build as iztiev, sudo only to activate. Root has no
      # SSH key, so it couldn't fetch private inputs (e.g. a git+ssh repo).
      rebuild = "nixos-rebuild switch --flake ~/nixos --sudo";
      rebuild-home = "nixos-rebuild switch --flake ~/nixos --sudo";
      cleanup = "sudo nix-env --delete-generations +2 --profile /nix/var/nix/profiles/system && nix-env --delete-generations +2 && sudo nix-collect-garbage -d && before=$(du -sb /nix/store | cut -f1) && sudo nix store optimise && after=$(du -sb /nix/store | cut -f1) && saved=$((before-after)) && echo Optimise freed: $(numfmt --to=iec-i --suffix=B $saved)";
      ytd = "yt-dlp --cookies-from-browser firefox -f 'bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio' --merge-output-format mp4";
    };
  };

  home.stateVersion = "25.11";
}
