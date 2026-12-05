/**
 * MCP Server：把网关里的 skill 暴露成标准 MCP 三类原语。
 *
 *   Tool     <skill id>              → 调 agent loop，返回文本 + structuredContent
 *   Prompt   <skill id>              → 把 SKILL.md 正文 + 入参拼成可直接用的 prompt
 *   Resource gateway://skills        → skill 索引
 *            gateway://skills/<id>   → skill 定义（含 input/output JSON Schema）
 *
 * 设计约束（改这块之前先读 backend/README.md 与 SECURITY.md）：
 *   1. 只新增对外入口，不动 /v1 SSE 协议 —— kit-agent 的映射表不能受牵连
 *   2. 鉴权沿用 GATEWAY_TOKEN / GATEWAY_TOKENS；tool 调用沿用同一份限流器
 *   3. 一次 MCP tool 调用 = 一次真金白银的模型请求，所以先校验入参、再限流、最后才 invoke
 *   4. 日志只记 userId / skillId / 事件类型，不记正文（见 log.ts）
 *   5. 无状态：每个 HTTP 请求一个新 McpServer，不保留跨请求的 session
 */
import type { Express, Request, RequestHandler } from "express";
import {
  McpServer,
  createMcpHandler,
  fromJsonSchema,
  type AuthInfo,
  type CallToolResult,
  type JsonSchemaType,
  type McpHttpHandler,
  type McpRequestContext,
  type ServerContext,
} from "@modelcontextprotocol/server";
import { createMcpExpressApp } from "@modelcontextprotocol/express";
import { toNodeHandler } from "@modelcontextprotocol/node";
import { invokeSkill, type GatewayEvent } from "./agent.js";
import { inputError, type Skill } from "./skills.js";
import { RateLimiter, tokenOf, userOf } from "./guard.js";
import { log } from "./log.js";

/** MCP 工具名只允许这些字符；目录名不合规时替换成下划线。 */
const SAFE_NAME = /^[A-Za-z0-9_-]+$/;

interface McpDeps {
  skills: Map<string, Skill>;
  limiter: RateLimiter;
  limitPerMin: number;
  /** 测试注入：不调模型也能跑通 tool 调用链路。 */
  invoke?: typeof invokeSkill;
}

function mcpName(id: string): string {
  const name = id.replace(/[^A-Za-z0-9_-]/g, "_");
  return SAFE_NAME.test(name) ? name : `skill_${name}`;
}

function schemaOf(schema: object) {
  return fromJsonSchema(schema as JsonSchemaType);
}

/** prompt 参数一律是字符串（MCP 的 prompts/get 就是这么传的），按 input schema 的类型再转回去。 */
function promptSchema(skill: Skill) {
  const raw = skill.inputSchema as {
    properties?: Record<string, { description?: unknown }>;
    required?: unknown;
  };
  const properties: Record<string, { type: "string"; description?: string }> = {};
  for (const [key, value] of Object.entries(raw.properties ?? {})) {
    properties[key] = {
      type: "string",
      ...(typeof value?.description === "string" ? { description: value.description } : {}),
    };
  }
  return schemaOf({
    type: "object",
    properties,
    ...(Array.isArray(raw.required) ? { required: raw.required } : {}),
  });
}

function promptArgs(skill: Skill, args: Record<string, unknown>): Record<string, unknown> {
  const types = (skill.inputSchema as { properties?: Record<string, { type?: unknown }> }).properties ?? {};
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(args)) {
    const type = types[key]?.type;
    if (typeof value !== "string") {
      out[key] = value;
    } else if (type === "integer") {
      out[key] = Number.parseInt(value, 10);
    } else if (type === "number") {
      out[key] = Number(value);
    } else if (type === "boolean") {
      out[key] = value === "true";
    } else {
      out[key] = value;
    }
  }
  return out;
}

function errorResult(message: string): CallToolResult {
  return { content: [{ type: "text", text: message }], isError: true };
}

/** 从 ServerContext 里拿 userId —— 我们自己的 auth 中间件把 userId 放进 authInfo.clientId。 */
function principalOf(ctx: ServerContext, fallback: string): string {
  return ctx.http?.authInfo?.clientId ?? fallback;
}

function registerSkill(server: McpServer, skill: Skill, deps: McpDeps, fallbackUser: string): void {
  const name = mcpName(skill.id);
  const invoke = deps.invoke ?? invokeSkill;

  server.registerTool(
    name,
    {
      title: skill.name,
      description: skill.description,
      inputSchema: schemaOf(skill.inputSchema),
      outputSchema: schemaOf(skill.outputSchema),
    },
    async (args, ctx) => {
      const userId = principalOf(ctx, fallbackUser);
      const bad = inputError(skill, args);
      if (bad) return errorResult(bad);

      // 限流只挡真正要花钱的调用；list/get/read 是免费的，不占额度
      if (deps.limiter.hit(userId)) {
        log.warn("mcp.rate.limit", { userId, skillId: skill.id });
        return errorResult(`每分钟最多 ${deps.limitPerMin} 次`);
      }

      log.info("mcp.tool.call", { userId, skillId: skill.id });
      let finalText = "";
      let output: unknown;
      let failure = "";
      try {
        await invoke(skill, args as Record<string, unknown>, undefined, (event: GatewayEvent) => {
          // 只留终态；text 增量块和工具过程不往 MCP 客户端灌，避免把 agent 内部细节外泄
          if (event.type === "result") {
            finalText = event.text;
            output = event.output;
          } else if (event.type === "error") {
            failure = event.message;
          }
        }, ctx.mcpReq.signal);
      } catch (e) {
        log.error("mcp.tool.failed", {
          userId,
          skillId: skill.id,
          error: e instanceof Error ? e.message : String(e),
        });
        return errorResult(`skill 执行失败: ${skill.id}`);
      }
      if (failure) return errorResult(failure);
      if (finalText === "" && output === undefined) {
        return errorResult(`skill 没有产出结果: ${skill.id}`);
      }

      const structured =
        output !== null && typeof output === "object" && !Array.isArray(output)
          ? (output as Record<string, unknown>)
          : undefined;
      return {
        content: [{ type: "text", text: finalText || JSON.stringify(output ?? null) }],
        ...(structured ? { structuredContent: structured } : {}),
      };
    }
  );

  server.registerPrompt(
    name,
    {
      title: skill.name,
      description: `${skill.description}（来自 SKILL.md 的 prompt 模板）`,
      argsSchema: promptSchema(skill),
    },
    (args) => {
      const parsed = promptArgs(skill, args as Record<string, unknown>);
      const bad = inputError(skill, parsed);
      if (bad) throw new Error(bad);
      const text =
        `${skill.prompt}\n\n` +
        `## 输入参数\n` +
        JSON.stringify(parsed, null, 2) +
        `\n\n## 输出要求\n最终回复必须是且仅是一个符合以下 JSON Schema 的对象：\n` +
        JSON.stringify(skill.outputSchema);
      return { messages: [{ role: "user" as const, content: { type: "text" as const, text } }] };
    }
  );

  server.registerResource(
    `skill-${name}`,
    `gateway://skills/${encodeURIComponent(skill.id)}`,
    {
      title: skill.name,
      description: `${skill.id} 的 skill 定义与输入/输出契约`,
      mimeType: "application/json",
    },
    async (uri) => ({
      contents: [
        {
          uri: uri.href,
          mimeType: "application/json",
          text: JSON.stringify(
            {
              id: skill.id,
              name: skill.name,
              description: skill.description,
              provider: skill.provider ?? null,
              model: skill.model ?? null,
              maxTurns: skill.maxTurns ?? null,
              tools: skill.tools,
              inputSchema: skill.inputSchema,
              outputSchema: skill.outputSchema,
              prompt: skill.prompt,
            },
            null,
            2
          ),
        },
      ],
    })
  );
}

/** 创建 MCP HTTP handler。工厂按请求执行，所以天然无状态、多用户隔离。 */
export function createMcpGatewayHandler(deps: McpDeps): McpHttpHandler {
  // 名字冲突就早失败：静默覆盖两个 skill 是灾难（客户端以为在调 A，实际跑的是 B）
  const names = new Map<string, string>();
  for (const skill of deps.skills.values()) {
    const name = mcpName(skill.id);
    const prev = names.get(name);
    if (prev && prev !== skill.id) {
      throw new Error(`MCP 工具名冲突: ${prev} 与 ${skill.id} 都映射成 ${name}`);
    }
    names.set(name, skill.id);
  }

  return createMcpHandler((mcpCtx: McpRequestContext) => {
    const server = new McpServer({
      name: "agent-gateway",
      version: "0.1.0",
    });
    const fallbackUser = mcpCtx.authInfo?.clientId ?? "default";
    for (const skill of deps.skills.values()) {
      registerSkill(server, skill, deps, fallbackUser);
    }

    server.registerResource(
      "skills-index",
      "gateway://skills",
      {
        title: "Skill 索引",
        description: "网关里所有可用 skill 的清单（id / 名称 / 描述）",
        mimeType: "application/json",
      },
      async (uri) => ({
        contents: [
          {
            uri: uri.href,
            mimeType: "application/json",
            text: JSON.stringify(
              [...deps.skills.values()].map((s) => ({
                id: s.id,
                name: s.name,
                description: s.description,
                toolName: mcpName(s.id),
                resourceUri: `gateway://skills/${encodeURIComponent(s.id)}`,
              })),
              null,
              2
            ),
          },
        ],
      })
    );

    return server;
  });
}

/** 复用网关的 token → userId，并把它放进 req.auth 交给 MCP 的 per-request 工厂。 */
export function mcpAuth(): RequestHandler {
  return (req, res, next) => {
    const userId = userOf(
      req.headers.authorization,
      process.env.GATEWAY_TOKENS,
      process.env.GATEWAY_TOKEN
    );
    if (!userId) {
      log.warn("auth.fail", { path: req.originalUrl.split("?")[0] });
      res.status(401).json({ error: "缺少或错误的 Bearer token" });
      return;
    }
    const auth: AuthInfo = {
      token: tokenOf(req.headers.authorization),
      clientId: userId,
      scopes: [],
    };
    (req as Request & { auth?: AuthInfo }).auth = auth;
    next();
  };
}

export interface MountMcpOptions {
  /** 挂载路径，默认 /mcp */
  path?: string;
  /** 允许访问 MCP 的 Host；不配就只允许 localhost（防 DNS rebinding） */
  allowedHosts?: string[];
  /** 允许访问 MCP 的 Origin；不配就只允许 localhost */
  allowedOrigins?: string[];
}

/**
 * 把 MCP 端点挂到现有 Express app 上。用子应用是为了复用 SDK 自带的
 * Host / Origin 校验（DNS rebinding 防护），同时不动 /v1 那批路由。
 */
export function mountMcp(app: Express, deps: McpDeps, options: MountMcpOptions = {}): McpHttpHandler {
  const path = options.path ?? "/mcp";
  const hosts = options.allowedHosts ?? [];
  const origins = options.allowedOrigins ?? [];
  // 不配白名单时 createMcpExpressApp 用 127.0.0.1 并自动装 localhost Host/Origin 校验；
  // 配了白名单才放开到 0.0.0.0，并只接受名单里的 Host/Origin。
  const subApp = createMcpExpressApp(
    hosts.length || origins.length
      ? {
          host: "0.0.0.0",
          ...(hosts.length ? { allowedHosts: hosts } : {}),
          ...(origins.length ? { allowedOrigins: origins } : {}),
        }
      : { host: "127.0.0.1" }
  );

  const handler = createMcpGatewayHandler(deps);
  const node = toNodeHandler(handler, {
    onerror: (e) => log.error("mcp.http.error", { error: e.message }),
  });
  subApp.all("/", mcpAuth(), (req: Request, res) => void node(req, res, req.body));
  app.use(path, subApp);

  log.info("mcp.mounted", { path, skills: [...deps.skills.keys()], hosts, origins });
  return handler;
}
