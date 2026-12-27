{ lib, cfg }:
let
  provider = value: models: {
    # Raw provider relays can bypass model parsing and selection.
    passthrough.allowed_routes = [ ];
    keys = [
      {
        name = "cadance-0";
        inherit value models;
        weight = 1;
      }
    ];
  };
in
{
  source_of_truth = "config.json";
  disable_onboarding = true;
  client = {
    allowed_origins = [ ];
    enforce_auth_on_inference = false;
    enable_logging = false;
    disable_content_logging = true;
    dump_errors_in_console_logs = false;
    allow_per_request_content_storage_override = false;
    allow_per_request_raw_override = false;
    allow_direct_keys = false;
    retain_content_in_object_storage = false;
    a2a_store_raw_request_response = false;
    mcp_disable_auto_tool_inject = true;
    bifrost_mcp_allow_writes = false;
    skills_external_client_url = "";
    a2a_external_client_url = "";
    bifrost_url = "";
  };
  framework.pricing.mcp_library_sync_interval = 0;
  skills_registry.enabled = false;
  logs_store.enabled = false;
  plugins = [
    {
      name = "telemetry";
      enabled = false;
    }
  ];
  providers =
    lib.optionalAttrs cfg.enableOpenAIModels {
      openai = provider "env.OPENAI_API_KEY" [
        "gpt-6-astra"
        "gpt-6.2-astra"
        "gpt-6.3-astra"
        "gpt-6.1-sol"
        "gpt-6.2-sol"
        "gpt-6.1-terra"
        "gpt-6-luna"
      ];
    }
    // lib.optionalAttrs cfg.enableAnthropicModels {
      anthropic = provider "env.ANTHROPIC_API_KEY" [
        "claude-haiku-5-5"
        "claude-sonnet-5-5"
        "claude-opus-5-5"
        "claude-opus-4-8"
      ];
    }
    // lib.optionalAttrs cfg.enableXAIModels {
      xai = provider "env.XAI_API_KEY" [
        "grok-4.7"
        "grok-4.3"
        "grok-4.20-0309-non-reasoning"
        "grok-imagine-image"
      ];
    }
    // lib.optionalAttrs cfg.enableDeepSeekModels {
      deepseek = provider "env.DEEPSEEK_API_KEY" [ "deepseek-flash" ];
    }
    // {
      fireworks = provider "env.FIREWORKS_AI_API_KEY" [
        "accounts/fireworks/models/deepseek-v4p1-flash-1017"
      ];
      kokoro = provider "unnecessary" [ "kokoro" ] // {
        network_config.base_url = "http://localhost:${toString cfg.kokoroTTS.port}";
        custom_provider_config = {
          base_provider_type = "openai";
          # Keyless providers bypass key-level model allowlists.
          is_key_less = false;
          allowed_requests = {
            speech = true;
            speech_stream = true;
            transcription = false;
          };
          request_path_overrides = { };
        };
      };
      whisper = provider "unnecessary" [ "whisper-1" ] // {
        network_config.base_url = "http://localhost:${toString cfg.whispercpp.port}";
        custom_provider_config = {
          base_provider_type = "openai";
          is_key_less = false;
          allowed_requests = {
            speech = false;
            speech_stream = false;
            transcription = true;
          };
          request_path_overrides.transcription = "/audio/transcriptions";
        };
      };
    };
}
