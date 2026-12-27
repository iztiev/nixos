# The model behind the WoW bots' chat (gaia: services.azeroth-server, CHATTER_*).
# Ollama runs here, on the RTX 4080 Super; bots talk only while rhea is on.
#
# Ollama has no login, so it listens on localhost only. rhea opens an SSH
# tunnel to gaia, which puts it on gaia's LAN address, port 11434: gaia's
# firewall keeps the LAN out, and the server's containers reach it as
# host.docker.internal. gaia can't connect to rhea by itself: rhea is behind
# another router, and the mesh policy (hosts/anthea) stops servers.
{ config, pkgs, ... }:
let
  model = "gemma4:12b-it-qat";
in
{
  services.ollama = {
    enable = true;
    # Compiled here on every Ollama or CUDA update (not in the binary cache), so for
    # this card only. (-vulkan doesn't build in this nixpkgs.)
    package = pkgs.ollama-cuda.override { cudaArches = [ "sm_89" ]; };
    loadModels = [ model ];   # downloaded in the background if missing
    environmentVariables = {
      # The model takes 8 GB of video memory; free again 10 minutes after the last
      # message. While someone plays, bots chat every few minutes, so it stays loaded.
      OLLAMA_KEEP_ALIVE = "10m";
      OLLAMA_CONTEXT_LENGTH = "4096";
      OLLAMA_NUM_PARALLEL = "1";      # as CHATTER_MAX_CONCURRENT on gaia
      OLLAMA_MAX_LOADED_MODELS = "1";
      OLLAMA_NO_CLOUD = "1";
    };
  };

  systemd.services.wow-chat-tunnel = {
    description = "Ollama for the WoW server on gaia";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "tailscaled.service" "ollama.service" ];
    startLimitIntervalSec = 0;   # gaia may be off for days
    serviceConfig = {
      User = "iztiev";
      Restart = "always";
      RestartSec = 30;
      # -F none: not iztiev's own ~/.ssh/config, which has another key for *.iztiev.dev
      ExecStart = toString [
        "${pkgs.openssh}/bin/ssh -NT -F none"
        "-i ${config.sops.secrets.id_rhea.path} -o IdentitiesOnly=yes"
        "-o BatchMode=yes -o ExitOnForwardFailure=yes"
        "-o ServerAliveInterval=15 -o ServerAliveCountMax=3"
        "-R 192.168.100.100:11434:127.0.0.1:11434"
        "iztiev@gaia.ts.iztiev.dev"
      ];
    };
  };
}
