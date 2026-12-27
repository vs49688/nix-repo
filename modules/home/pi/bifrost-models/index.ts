import type { ExtensionAPI, ProviderChatModelConfig } from "@earendil-works/pi-coding-agent";

const DEFAULT_BASE_URL = "http://127.0.0.1:8080"; // SSH forward to CADANCE
const chatProviders = new Set(["anthropic", "deepseek", "fireworks", "openai", "xai"]);

interface BifrostModel {
  id: string;
  name?: string;
  context_length?: number;
  max_input_tokens?: number;
  max_output_tokens?: number;
  architecture?: { input_modalities?: string[]; output_modalities?: string[] };
  supported_parameters?: string[];
  reasoning?: { supported_efforts?: string[] };
  pricing?: {
    prompt?: string;
    completion?: string;
    input_cache_read?: string;
    input_cache_write?: string;
  };
}

const perMillion = (perToken?: string) => {
  const rate = Number(perToken);
  return Number.isFinite(rate) ? rate * 1e6 : 0;
};

function toModel(model: BifrostModel, baseUrl: string): ProviderChatModelConfig | undefined {
  const [provider, name] = model.id.split("/");
  const modalities = model.architecture?.output_modalities;
  if (!name || !chatProviders.has(provider) || name === "grok-imagine-image" ||
      (modalities?.length && !modalities.includes("text"))) {
    return;
  }

  const anthropic = provider === "anthropic";
  const openai = provider === "openai";
  const deepseek = provider === "deepseek";
  return {
    id: model.id,
    name: model.name ?? model.id,
    api: anthropic ? "anthropic-messages" : openai ? "openai-responses" : "openai-completions",
    baseUrl: anthropic ? `${baseUrl}/anthropic` : `${baseUrl}/v1`,
    reasoning: anthropic || openai || deepseek ||
      (model.reasoning?.supported_efforts?.length ?? 0) > 0 ||
      (model.supported_parameters?.some((name) => name === "reasoning" || name === "reasoning_effort") ?? false),
    input: model.architecture?.input_modalities?.includes("image") ? ["text", "image"] : ["text"],
    cost: {
      input: perMillion(model.pricing?.prompt),
      output: perMillion(model.pricing?.completion),
      cacheRead: perMillion(model.pricing?.input_cache_read),
      cacheWrite: perMillion(model.pricing?.input_cache_write),
    },
    contextWindow: model.context_length ?? model.max_input_tokens ?? 128000,
    maxTokens: model.max_output_tokens ?? 16384,
    compat: anthropic
      ? { forceAdaptiveThinking: true }
      : openai
        ? undefined
        : {
            supportsStore: false,
            ...(deepseek ? {
              requiresReasoningContentOnAssistantMessages: true,
              thinkingFormat: "deepseek" as const,
            } : {}),
          },
  };
}

export default function (pi: ExtensionAPI) {
  let models: ProviderChatModelConfig[] = [];
  pi.registerProvider("bifrost", {
    name: "Bifrost",
    baseUrl: DEFAULT_BASE_URL,
    api: "openai-completions",
    // Pi's SDKs require a credential value. Inference on this listener is unauthenticated.
    apiKey: "unnecessary",
    refreshModels: async ({ signal, allowNetwork, baseUrl = DEFAULT_BASE_URL }) => {
      if (signal.aborted || process.env.PI_OFFLINE !== undefined) return models;

      const origin = baseUrl.replace(/\/+$/, "");
      try {
        const loopback = ["localhost", "127.0.0.1", "[::1]"].includes(new URL(origin).hostname);
        if (!allowNetwork && !loopback && models.length) return models;

        const response = await fetch(`${origin}/v1/models`, { signal });
        if (!response.ok) return models;
        const body = (await response.json()) as { data?: BifrostModel[] };
        if (!Array.isArray(body.data)) return models;
        models = body.data.flatMap((entry) => {
          const model = toModel(entry, origin);
          return model ? [model] : [];
        });
      } catch (error) {
        if (!signal.aborted) console.error(`[bifrost-models] ${origin}: ${error}`);
      }
      return models;
    },
  });
}
