/**
 * 网关的模型 provider 配置。
 *
 * 网关的 agent loop 跑在 claude-agent-sdk 上，所以这里的 provider 指的是
 * SDK 支持的「Claude 协议栈背后的服务」：Anthropic 官方、Bedrock、以及
 * Anthropic 兼容网关（OpenAI / Gemini / DeepSeek 等由网关自己做协议转换）。
 * 端上（dart_agent_core）支持的更广，见 kit-agent/lib/src/model_provider.dart。
 */
export const GATEWAY_PROVIDERS = ["anthropic", "bedrock", "compat"] as const;
export type GatewayProvider = (typeof GATEWAY_PROVIDERS)[number];
export const DEFAULT_GATEWAY_MODEL = "claude-opus-5-5";

export interface GatewayModelConfig {
  provider: GatewayProvider;
  model: string;
  /** 传给 claude-agent-sdk 子进程的完整环境变量（凭据只在服务端）。 */
  env: Record<string, string | undefined>;
}

interface ResolveInput {
  /** skill frontmatter 的 provider，优先级最高。 */
  skillProvider?: string;
  /** skill frontmatter 的 model，优先级最高。 */
  skillModel?: string;
  env: Record<string, string | undefined>;
}

function pick(...values: (string | undefined)[]): string | undefined {
  for (const value of values) {
    if (typeof value === "string" && value.trim() !== "") return value.trim();
  }
  return undefined;
}

function parseProvider(value: string | undefined): GatewayProvider {
  const id = (value ?? "anthropic").trim().toLowerCase();
  if (id === "anthropic" || id === "claude") return "anthropic";
  if (id === "bedrock") return "bedrock";
  if (id === "compat" || id === "custom" || id === "custom-endpoint") return "compat";
  throw new Error(
    `未知模型 provider: ${value}（可选：${GATEWAY_PROVIDERS.join(" / ")}）`
  );
}

/** 解析最终 provider + model，并生成 SDK 子进程需要的环境变量。 */
export function resolveGatewayModel(input: ResolveInput): GatewayModelConfig {
  const provider = parseProvider(
    pick(input.skillProvider, input.env.AGENT_PROVIDER)
  );
  const model = pick(input.skillModel, input.env.AGENT_MODEL, input.env.MODEL_NAME)
    ?? DEFAULT_GATEWAY_MODEL;
  const env: Record<string, string | undefined> = { ...input.env };

  switch (provider) {
    case "anthropic":
      // 通用名优先，兼容已有的 ANTHROPIC_* 配置。
      env.ANTHROPIC_API_KEY = pick(env.MODEL_API_KEY, env.ANTHROPIC_API_KEY);
      env.ANTHROPIC_AUTH_TOKEN = pick(env.MODEL_AUTH_TOKEN, env.ANTHROPIC_AUTH_TOKEN);
      env.ANTHROPIC_BASE_URL = pick(env.MODEL_BASE_URL, env.ANTHROPIC_BASE_URL);
      break;

    case "compat": {
      const baseUrl = pick(env.MODEL_BASE_URL, env.ANTHROPIC_BASE_URL);
      if (!baseUrl) {
        throw new Error("provider compat 需要 MODEL_BASE_URL（或 ANTHROPIC_BASE_URL）");
      }
      env.ANTHROPIC_BASE_URL = baseUrl;
      env.ANTHROPIC_AUTH_TOKEN = pick(
        env.MODEL_API_KEY,
        env.MODEL_AUTH_TOKEN,
        env.ANTHROPIC_AUTH_TOKEN
      );
      // 有 AUTH_TOKEN 就别再留 API KEY：SDK 会拿它走官方 key 那条路，
      // 绕过自建网关的鉴权。
      if (env.ANTHROPIC_AUTH_TOKEN) delete env.ANTHROPIC_API_KEY;
      break;
    }

    case "bedrock":
      env.AWS_REGION = pick(env.MODEL_REGION, env.AWS_REGION);
      env.AWS_ACCESS_KEY_ID = pick(env.MODEL_ACCESS_KEY_ID, env.AWS_ACCESS_KEY_ID);
      env.AWS_SECRET_ACCESS_KEY = pick(
        env.MODEL_SECRET_ACCESS_KEY,
        env.AWS_SECRET_ACCESS_KEY
      );
      env.AWS_SESSION_TOKEN = pick(env.MODEL_SESSION_TOKEN, env.AWS_SESSION_TOKEN);
      if (!env.AWS_REGION || !env.AWS_ACCESS_KEY_ID || !env.AWS_SECRET_ACCESS_KEY) {
        throw new Error(
          "provider bedrock 需要 MODEL_REGION / MODEL_ACCESS_KEY_ID / MODEL_SECRET_ACCESS_KEY"
        );
      }
      // 别让残留的 Anthropic key 把 SDK 拉回官方 API。
      delete env.ANTHROPIC_API_KEY;
      delete env.ANTHROPIC_AUTH_TOKEN;
      delete env.ANTHROPIC_BASE_URL;
      break;
  }

  return { provider, model, env };
}
