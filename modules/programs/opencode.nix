{
  flake.modules.homeManager.opencode =
    {
      host,
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let
      baseConfig = {
        "$schema" = "https://opencode.ai/config.json";
        permission = {
          edit = "ask";
          bash = "ask";
        };
        lsp = true;
      };

      ollamaProvider = {
        "llama.cpp" = {
          npm = "@ai-sdk/openai-compatible";
          name = "Ollama";
          options = {
            baseURL = "http://10.0.20.100:9931/v1";
            apiKey = "{env:LLAMA_API}";
          };
          models = {
            "unsloth/Qwen4-35B-A3B-GGUF:Q4_K_XL" = {
              name = "Qwen4-35B-A3B-GGUF:Q4_K_XL";
              modelID = "Qwen4-35B-A3B-GGUF:Q4_K_XL";
              tools = true;
            };
            "unsloth/Qwen3.6-35B-A3B-MTP-GGUF:IQ4_NL" = {
              name = "Qwen3.6-35B-A3B-MTP-GGUF:UD-IQ4_NL";
              modelID = "Qwen3.6-35B-A3B-MTP-GGUF:UD-IQ4_NL";
              tools = true;
            };
          };
        };
      };

      providerConfig =
        if
          builtins.elem host.name [
            "Ubuntu"
            "MacBookAirM1"
            "beelink"
          ]
        then
          ollamaProvider
        else if host.name == "MacBookAirM3" then
          ollamaProvider
          // {
            vllm = {
              npm = "@ai-sdk/openai-compatible";
              name = "vllm";
              options = {
                baseURL = "http://node1.ai.dsi.dhcp.uhasselt.be:8000/v1";
                apiKey = "{env:WORK_VLLM_API}";
              };
              models."unsloth/Qwen3.8-27B-NVFP4" = {
                name = "unsloth/Qwen3.8-27B-NVFP4";
                modelID = "unsloth/Qwen3.8-27B-NVFP4";
                think = "high";
                tools = true;
              };
            };
            litellm = {
              npm = "@ai-sdk/openai-compatible";
              name = "vllm";
              options = {
                baseURL = "http://simlab.dhcp.uhasselt.be:8082/v1";
                apiKey = "{env:WORK_LITELLM_USER_API}";
              };
              models."unsloth/Qwen3.8-27B-NVFP4" = {
                name = "unsloth/Qwen3.8-27B-NVFP4";
                modelID = "unsloth/Qwen3.8-27B-NVFP4";
                think = "high";
                tools = true;
              };
            };
          }
        else
          null;
    in
    {
      home = {
        sessionVariables = {
          LLAMA_API = "$(cat ${osConfig.sops.secrets.llama-api.path})";
          WORK_VLLM_API = "$(cat ${osConfig.sops.secrets.work-vllm-api.path})";
          WORK_LITELLM_ADMIN_API = "$(cat ${osConfig.sops.secrets.work-litellm-admin-api.path})";
          WORK_LITELLM_USER_API = "$(cat ${osConfig.sops.secrets.work-litellm-user-api.path})";
        };

        packages = [ pkgs.opencode ];

        file = pkgs.lib.mkIf (providerConfig != null) {
          ".config/opencode/opencode.json".text = builtins.toJSON (
            baseConfig // { provider = providerConfig; }
          );
        };
      };
    };
}
