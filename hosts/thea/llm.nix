# thea's "llm" boot entry (specialisation.llm in default.nix): a headless
# model server. No desktop (roles.homeServer, as gaia); llama-server on the
# GPU, reached over the tailnet by agents on other machines (pi on rhea and
# gaia: modules/home-manager/ai/pi.nix).
#
# Its chat page in a browser: http://thea:8080 (or http://100.64.0.5:8080).
# Not http://thea.ts.iztiev.dev:8080: browsers force HTTPS on every .dev
# name (HSTS preload), and llama-server speaks plain HTTP. API clients like
# pi aren't affected.
#
# llama-server runs as a router: it lists every model and loads the one a
# request names, unloading the previous one (one at a time: two big models
# don't fit). Switching takes 5-20 s. Models:
#   - the catalog, llm-models.nix: pinned in the Nix store, with their own
#     settings. To keep a model, add it there.
#   - anything in /var/lib/llm-models (iztiev may write there), for trying a
#     model without a rebuild: drop a .gguf in, it is listed at once, with
#     the defaults below.
#
# Measured on thea, 2026-12-20 (llama.cpp b12977, Vulkan on the Adreno X2-90,
# Inkling 2 Mini):
#   - generation ~9 tok/s, ~8 tok/s at 32K context; prompt processing only
#     ~56-70 tok/s (25K tokens: ~7 minutes), the real limit
#   - GPU, not CPU: same speed at first, but the CPU halves by 16K context
#   - IQ4_NL weights: UD-Q4_K_M is a quarter slower
#   - q4_0 context cache: same recall (needle at 25K) and speed as q8_0, and
#     1M context fits with room to spare (q8_0 at 1M: ~1 GB left)
#   - 2 requests at once: ~6 tok/s each, 11.8 total
{ lib, pkgs, ... }:
let
  modelsDir = "/var/lib/llm-models";
  catalog = import ./llm-models.nix;

  # Router presets: "*" holds the defaults for every model (the folder's
  # too), a section per catalog model adds its file and settings.
  presets = pkgs.writeText "llm-presets.ini" ("version = 1\n\n" + lib.generators.toINI { } (
    {
      "*" = {
        n-gpu-layers = 99;
        flash-attn = "on";
        # A model from the folder: a modest context, full-quality cache
        ctx-size = 65536;
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";
      };
    }
    // lib.mapAttrs (_: m: m.settings // {
      model = toString (pkgs.fetchurl m.file);
    }) catalog
  ));
in
{
  system.nixos.tags = [ "llm" ];

  roles.desktop.enable = lib.mkForce false;
  roles.homeServer.enable = true;
  services.cosmic.enable = lib.mkForce false;
  hardware.asus-zenbook-a16.audio.enable = lib.mkForce false;

  # From roles.desktop, still needed here: Wi-Fi (its saved networks are
  # NetworkManager/iwd state on disk, shared with the desktop entry).
  networking.networkmanager.enable = true;
  networking.networkmanager.wifi.backend = "iwd";
  networking.wireless.enable = false;

  # COSMIC brought system76-power; power-profile-auto (default.nix) needs it.
  hardware.system76.power-daemon.enable = true;

  # COSMIC also brought the GPU drivers (Mesa in /run/opengl-driver). Without
  # them Vulkan finds no device and llama-server quietly runs on the CPU.
  hardware.graphics.enable = true;

  # ── Model server ──
  systemd.tmpfiles.rules = [ "d ${modelsDir} 0755 iztiev users -" ];

  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp-vulkan;
    settings = {
      # On every interface, but the firewall only lets the tailnet in
      # (tailscale0 is trusted, port 8080 is closed elsewhere). Who on the
      # tailnet may connect: anthea's policy (hosts/anthea).
      host = "0.0.0.0";
      port = 8080;
      models-preset = "${presets}";
      models-dir = modelsDir;
      models-max = 1;
    };
  };

  # Mesa reports 3/4 of RAM as GPU memory by default (34.9 GiB here); 0.9
  # gives 41.9 GiB. Nothing else runs in this entry.
  systemd.services.llama-cpp.environment.heap_memory_percent = "0.9";
}
