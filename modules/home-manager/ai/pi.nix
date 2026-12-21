# pi (the coding agent, llm-agents overlay) with thea's model server as a
# provider (hosts/thea/llm.nix: llama-server in thea's "llm" boot entry,
# reached over the tailnet). Imported by the hosts that use it: rhea, gaia;
# the tailnet policy must let them reach thea:8080 (hosts/anthea). Pick a model in pi with /model; Ctrl+S there
# makes it the default (pi keeps that in its own settings.json, not here).
#
# Two ways in:
#   - provider "thea": the catalog models (hosts/thea/llm-models.nix), with
#     their context size and thinking levels
#   - pi's built-in llama.cpp provider (LLAMA_BASE_URL): asks the router for
#     every model it has, the ones dropped in thea's /var/lib/llm-models too
{ pkgs, lib, ... }:
let
  catalog = import ../../../hosts/thea/llm-models.nix;
  baseUrl = "http://thea.ts.iztiev.dev:8080";
  piLevels = [ "off" "minimal" "low" "medium" "high" "xhigh" "max" ];
in
{
  home.packages = [ pkgs.llm-agents.pi ];

  home.sessionVariables.LLAMA_BASE_URL = baseUrl;

  home.file.".pi/agent/models.json".text = builtins.toJSON {
    providers.thea = {
      name = "thea (llama.cpp)";
      baseUrl = "${baseUrl}/v1";
      api = "openai-completions";
      apiKey = "none";   # llama-server asks for no key; pi needs one set
      compat = {
        supportsDeveloperRole = false;
        thinkingFormat = "openai";       # reasoning_effort, which the templates read
        maxTokensField = "max_tokens";
      };
      models = lib.mapAttrsToList (id: m: {
        inherit id;
        name = "${m.description} (thea)";
        reasoning = m ? thinkingLevels;
        # pi's levels to the template's, in order (off = the lowest)
        thinkingLevelMap = lib.optionalAttrs (m ? thinkingLevels)
          (lib.listToAttrs (lib.zipListsWith lib.nameValuePair piLevels m.thinkingLevels));
        input = [ "text" ];
        contextWindow = m.contextWindow;
        # Caps a reply: models can loop while reasoning
        maxTokens = 32768;
        cost = { input = 0; output = 0; cacheRead = 0; cacheWrite = 0; };
      }) catalog;
    };
  };
}
