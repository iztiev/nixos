# The model catalog of thea's model server (llm.nix), plain data so that
# clients can read it too (pi on rhea and gaia: modules/home-manager/ai/pi.nix).
#
# Each entry: the GGUF, pinned (Hugging Face resolve URL at a fixed repo
# revision, and its SHA-256, from the repo's file list / LFS oid), and the
# llama-server options for it (no leading dashes; on top of llm.nix's
# defaults). The name is the model id clients ask for.
#
# A file already downloaded goes into the store without downloading it again:
#   nix-store --add-fixed sha256 <file>   (the file name must match `name`)
{
  inkling-2-mini = {
    description = "Inkling 2 Mini";
    # ggml-org's IQ4_NL: mainline llama.cpp (Unsloth's need its fork or a
    # newer build); on thea faster than UD-Q4_K_M (measured, llm.nix)
    file = {
      name = "Inkling-2-Mini-IQ4_NL.gguf";
      url = "https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF/resolve/0bdc580634ceac4c4d921f452777bf44228de9af/Inkling-2-Mini-IQ4_NL.gguf";
      sha256 = "cbdf3fa9dc50a4124977980f37da4f1fa764b0cfe800d275cd43d26ce2a81af4";
    };
    contextWindow = 1048576;
    settings = {
      # 1M tokens shared by 2 parallel requests (kv-unified): each may grow
      # to 1M while the total fits. q4_0 cache: same recall as q8_0 here.
      ctx-size = 1048576;
      parallel = 2;
      kv-unified = true;
      cache-type-k = "q4_0";
      cache-type-v = "q4_0";
      # Thinking Machines' recommended sampling
      temp = "1.0";
      top-p = "1.0";
      top-k = 0;
      min-p = "0.0";
    };
    # The chat template's reasoning_effort values ("none" still thinks a
    # little: the model has an effort floor)
    thinkingLevels = [ "none" "minimal" "low" "medium" "high" "xhigh" "max" ];
  };
}
