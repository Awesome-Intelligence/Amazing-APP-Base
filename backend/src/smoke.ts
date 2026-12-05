/** 冒烟检查（不花 token，不连网）：skill 能加载、契约是合法 JSON Schema、parseOutput 行为正确。 */
import assert from "node:assert";
import { generateKeyPairSync } from "node:crypto";
import type { AddressInfo } from "node:net";
import { fileURLToPath } from "node:url";
import express from "express";
import { loadSkills, inputError, parseOutput } from "./skills.js";
import { abortOnDisconnect } from "./sse.js";
import { mayResume, RateLimiter, userOf } from "./guard.js";
import { fcmTargetFromEnv, ntfyTargetFromEnv, publishFcm, publishNtfy } from "./notify.js";
import { type McpHttpHandler } from "@modelcontextprotocol/server";
import { createMcpGatewayHandler, mountMcp } from "./mcp.js";
import type { invokeSkill } from "./agent.js";
import {
  DEFAULT_GATEWAY_MODEL,
  resolveGatewayModel,
} from "./model_provider.js";

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

const skills = loadSkills(fileURLToPath(new URL("../skills/", import.meta.url)));
assert.ok(skills.size > 0, "skills 目录是空的，至少要有一个 skill");

const summarize = skills.get("summarize");
assert.ok(summarize, "缺 demo skill: summarize");

// input 契约
assert.equal(inputError(summarize!, { text: "你好" }), null);
assert.ok(inputError(summarize!, {}), "空 input 应该被契约拦下");

// output 契约 + 围栏容错
const good = parseOutput(summarize!, '好的，结果如下：\n```json\n{"summary":"短摘要","keywords":["a"]}\n```');
assert.ok(good.ok, `合法输出被误判: ${!good.ok ? good.error : ""}`);
const bad = parseOutput(summarize!, '{"summary":123}');
assert.ok(!bad.ok, "类型不对的 output 应该被拦下");

// 模型 provider 解析：默认值、skill 覆盖、必填校验，全程不联网
const defaults = resolveGatewayModel({ env: {} });
assert.equal(defaults.provider, "anthropic");
assert.equal(defaults.model, DEFAULT_GATEWAY_MODEL);

const overridden = resolveGatewayModel({
  skillProvider: "COMPAT",
  skillModel: "my-model",
  env: {
    MODEL_BASE_URL: "https://proxy.example.com/v1",
    MODEL_API_KEY: "k",
    ANTHROPIC_API_KEY: "official-key",
  },
});
assert.equal(overridden.provider, "compat");
assert.equal(overridden.model, "my-model");
assert.equal(overridden.env.ANTHROPIC_BASE_URL, "https://proxy.example.com/v1");
assert.equal(overridden.env.ANTHROPIC_AUTH_TOKEN, "k");
assert.equal(overridden.env.ANTHROPIC_API_KEY, undefined, "compat 不能留官方 key");

const bedrock = resolveGatewayModel({
  skillProvider: "bedrock",
  env: {
    MODEL_REGION: "us-east-1",
    MODEL_ACCESS_KEY_ID: "ak",
    MODEL_SECRET_ACCESS_KEY: "sk",
  },
});
assert.equal(bedrock.env.AWS_REGION, "us-east-1");
assert.equal(bedrock.env.AWS_ACCESS_KEY_ID, "ak");
assert.equal(bedrock.env.AWS_SECRET_ACCESS_KEY, "sk");

assert.throws(
  () => resolveGatewayModel({ skillProvider: "compat", env: {} }),
  /MODEL_BASE_URL/
);
assert.throws(
  () => resolveGatewayModel({ skillProvider: "bedrock", env: {} }),
  /MODEL_REGION/
);
assert.throws(
  () => resolveGatewayModel({ skillProvider: "nope", env: {} }),
  /未知模型 provider/
);

console.log(`smoke 通过: ${skills.size} 个 skill（${[...skills.keys()].join(", ")}）`);

/**
 * SSE 断连检测：body 读完**不能** abort，客户端真的断开才 abort。
 * （req 的 'close' 在 body 读完就触发，用它会把 agent 立刻掐掉。）
 */
async function checkAbortOnDisconnect() {
  const app = express();
  app.use(express.json());
  let controller: AbortController | undefined;
  app.post("/probe", (_req, res) => {
    controller = abortOnDisconnect(res);
    res.writeHead(200, { "Content-Type": "text/event-stream" });
    res.write("data: open\n\n");
  });
  const server = app.listen(0);
  const port = (server.address() as AddressInfo).port;

  const clientAbort = new AbortController();
  const resp = await fetch(`http://127.0.0.1:${port}/probe`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: "{}",
    signal: clientAbort.signal,
  });
  // 读到服务端开流为止 —— 此时 body 已解析完
  await resp.body?.getReader().read();

  assert.ok(controller, "probe 没拿到 AbortController");
  assert.equal(controller.signal.aborted, false, "body 一读完就 abort 了 —— 又踩了 req 'close' 的坑");

  clientAbort.abort(); // 客户端断开
  for (let i = 0; i < 50 && !controller.signal.aborted; i++) await sleep(20);
  assert.ok(controller.signal.aborted, "客户端断了但没 abort");

  server.closeAllConnections();
  server.close();
}

await checkAbortOnDisconnect();
console.log("smoke 通过: SSE 断连检测");

/**
 * 安全边界自检：鉴权 → userId、session 归属、限流。
 * 这三条出错的后果是「接着别人的会话跑」或者「刷爆模型账单」，必须挡住。
 */
function checkGuards() {
  // 鉴权
  const multi = "alice:tok-a,bob:tok-b";
  assert.equal(userOf("Bearer tok-a", multi), "alice", "alice 的 token 应该认出 alice");
  assert.equal(userOf("Bearer tok-b", multi), "bob");
  assert.equal(userOf("Bearer tok-c", multi), null, "别人的 token 不能被认出来");
  assert.equal(userOf("", multi), null, "没带 token 不能通过");
  assert.equal(userOf("Bearer x", undefined, "single"), null, "单用户模式也要验 token");
  assert.equal(userOf("Bearer single", undefined, "single"), "default");
  assert.equal(userOf("", undefined, undefined), "default", "没配 token = 本机开发，放行");

  // session 归属
  const registry = new Map<string, string>([["s1", "alice"]]);
  assert.equal(mayResume(registry, "s1", "alice"), "resume", "自己的 session 要能接着跑");
  assert.equal(mayResume(registry, "s1", "bob"), "forbidden", "别人的 session 必须拒绝");
  assert.equal(mayResume(registry, "s-unknown", "bob"), "new", "没见过的 session 当新的，别 resume");

  // 限流
  const limiter = new RateLimiter(3, () => 1000);
  assert.equal(limiter.hit("u"), false);
  assert.equal(limiter.hit("u"), false);
  assert.equal(limiter.hit("u"), false);
  assert.equal(limiter.hit("u"), true, "第 4 次要超限");
  assert.equal(limiter.hit("other"), false, "限流要按 key 分开");
}

checkGuards();
console.log("smoke 通过: 鉴权 / session 归属 / 限流");

/**
 * 推送通道自检：ntfy 的请求长什么样、FCM 的 token 怎么换、发了几个成功。
 * 全部用假 fetch —— 不连网、不花钱。
 */
async function checkNotify() {
  const calls: { url: string; method?: string; headers?: Record<string, string>; body?: string }[] = [];
  const fakeFetch = async (
    url: string,
    init?: { method?: string; headers?: Record<string, string>; body?: string },
  ) => {
    calls.push({ url, ...init });
    return { ok: true, status: 200, text: async () => JSON.stringify({ access_token: "at-1" }) };
  };

  // ntfy
  const target = ntfyTargetFromEnv({ NTFY_TOPIC: "demo-topic", NTFY_TOKEN: "tk_x" } as never);
  assert.ok(target, "配了 NTFY_TOPIC 就该有目标");
  assert.equal(target!.server, "https://ntfy.sh");
  await publishNtfy({ title: "标题", body: "正文" }, target!, fakeFetch as never);
  assert.equal(calls.at(-1)!.url, "https://ntfy.sh/demo-topic");
  assert.equal(calls.at(-1)!.headers!["authorization"], "Bearer tk_x");
  assert.deepEqual(JSON.parse(calls.at(-1)!.body!), {
    topic: "demo-topic",
    title: "标题",
    message: "正文",
  });

  // 没配主题 = 不走 ntfy
  assert.equal(ntfyTargetFromEnv({} as never), null);

  // FCM：现生成一把 RSA 私钥，走完整的换 token + 发消息
  const { privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
  const fcm = fcmTargetFromEnv({
    FCM_PROJECT_ID: "proj-1",
    FCM_SERVICE_ACCOUNT_JSON: JSON.stringify({
      client_email: "sa@x.iam",
      private_key: privateKey.export({ type: "pkcs8", format: "pem" }).toString(),
    }),
  } as never);
  assert.ok(fcm, "配全了 FCM 就该有目标");
  const sent = await publishFcm(
    { title: "标题", body: "正文" },
    fcm!,
    ["token-a", "token-b"],
    fakeFetch as never,
  );
  assert.equal(sent, 2, "两个 token 都该发成功");
  const tokenCall = calls.find((c) => c.url.includes("oauth2.googleapis.com"))!;
  assert.ok(tokenCall, "应该先换 access token");
  const assertion = new URLSearchParams(tokenCall.body!).get("assertion")!;
  assert.equal(assertion.split(".").length, 3, "JWT 应该是三段");
  const msgCall = calls.find((c) => c.url.includes("messages:send"))!;
  assert.equal(msgCall.url, "https://fcm.googleapis.com/v1/projects/proj-1/messages:send");
  assert.equal(JSON.parse(msgCall.body!).message.token, "token-a");
}

await checkNotify();
console.log("smoke 通过: 推送通道（ntfy / FCM）");

/**
 * MCP Server 自检：三类原语都能列/读，且 fake invoke 证明「契约不过就不花钱、过了才跑 agent」。
 * 全程不连模型、不联网。
 */
async function checkMcp() {
  const invoked: { skillId: string; input: unknown; sessionId?: string }[] = [];
  const fakeInvoke = (async (skill, input, sessionId, onEvent) => {
    invoked.push({ skillId: skill.id, input, sessionId });
    onEvent({ type: "start", sessionId: "s-smoke" });
    onEvent({
      type: "result",
      text: `摘要：${(input as { text: string }).text}`,
      output: { summary: "短摘要", keywords: ["a"] },
    });
    return { sessionId: "s-smoke" };
  }) as typeof invokeSkill;

  const authInfo = { token: "tok-smoke", clientId: "alice", scopes: [] };

  const call = async (
    handler: McpHttpHandler,
    method: string,
    params?: Record<string, unknown>
  ) => {
    const res = await handler.fetch(
      new Request("http://localhost/mcp", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          accept: "application/json, text/event-stream",
        },
        body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, ...(params ? { params } : {}) }),
      }),
      { authInfo }
    );
    const raw = await res.text();
    const dataLine = raw.split("\n").find((line) => line.startsWith("data: "));
    const payload = JSON.parse(dataLine ? dataLine.slice(6) : raw) as {
      result?: Record<string, unknown>;
      error?: { message?: string };
    };
    assert.ok(!payload.error, `MCP ${method} 失败: ${payload.error?.message ?? raw}`);
    assert.ok(payload.result, `MCP ${method} 没返回 result: ${raw}`);
    return payload.result!;
  };

  const handler = createMcpGatewayHandler({
    skills,
    limiter: new RateLimiter(100),
    limitPerMin: 100,
    invoke: fakeInvoke,
  });

  // Tools：schema 来自 SKILL.md 的 input/output frontmatter
  const tools = ((await call(handler, "tools/list")).tools ?? []) as {
    name: string;
    inputSchema?: object;
    outputSchema?: object;
  }[];
  const tool = tools.find((t) => t.name === "summarize");
  assert.ok(tool, "MCP tools/list 里应该有 summarize");
  assert.match(JSON.stringify(tool!.inputSchema), /"text"/, "tool 入参 schema 要带 text");
  assert.match(JSON.stringify(tool!.outputSchema), /"summary"/, "tool 输出 schema 要带 summary");

  // Prompts：参数一律字符串，按 input schema 转回 integer
  const prompts = (await call(handler, "prompts/list")).prompts as { name: string }[];
  assert.ok(prompts.some((p) => p.name === "summarize"), "MCP prompts/list 里应该有 summarize");
  const prompt = await call(handler, "prompts/get", {
    name: "summarize",
    arguments: { text: "你好", maxWords: "50" },
  });
  const promptText = (prompt.messages as { content: { text: string } }[])[0].content.text;
  assert.match(promptText, /你是文本摘要助手/, "prompt 要带 SKILL.md 正文");
  assert.match(promptText, /"maxWords": 50/, "prompt 参数要按 schema 转回数字");

  // Resources：索引 + 单个 skill 的定义与契约
  const resources = (await call(handler, "resources/list")).resources as { uri: string }[];
  assert.ok(resources.some((r) => r.uri === "gateway://skills"), "缺 skill 索引 resource");
  assert.ok(
    resources.some((r) => r.uri === "gateway://skills/summarize"),
    "缺 summarize 的 skill 定义 resource"
  );
  const doc = await call(handler, "resources/read", { uri: "gateway://skills/summarize" });
  const contents = doc.contents as { text?: string }[];
  const skillDoc = JSON.parse(contents[0].text ?? "{}") as { id?: string; inputSchema?: object };
  assert.equal(skillDoc.id, "summarize");
  assert.ok(skillDoc.inputSchema, "resource 里要带 input schema");

  // 契约不过 → 直接报错，绝不能调模型
  const badCall = await call(handler, "tools/call", { name: "summarize", arguments: {} });
  assert.equal(badCall.isError, true, "空 input 必须被契约拦下");
  assert.equal(invoked.length, 0, "契约失败不能触发模型调用");

  // 契约通过 → 才跑 agent，返回文本 + structuredContent
  const goodCall = await call(handler, "tools/call", {
    name: "summarize",
    arguments: { text: "一段文本" },
  });
  assert.equal(goodCall.isError, undefined, `合法调用不该报错: ${JSON.stringify(goodCall)}`);
  assert.equal((goodCall.structuredContent as { summary?: string }).summary, "短摘要");
  assert.equal(invoked.length, 1, "合法调用应该恰好跑一次 agent");
  assert.equal(invoked[0].sessionId, undefined, "MCP 调用必须是无状态的");

  // 限流：MCP tool 调用和 /v1/invoke 共用同一道账单闸门
  const limited = createMcpGatewayHandler({
    skills,
    limiter: new RateLimiter(0),
    limitPerMin: 0,
    invoke: fakeInvoke,
  });
  const limitedCall = await call(limited, "tools/call", {
    name: "summarize",
    arguments: { text: "一段文本" },
  });
  assert.equal(limitedCall.isError, true, "超限额必须挡住");
  assert.equal(invoked.length, 1, "被限流的调用不能触发模型");
}

await checkMcp();
console.log("smoke 通过: MCP Server（Tools / Prompts / Resources / 鉴权限流）");

/** 真 HTTP 挂载：/mcp 要走网关的 Bearer token，且子应用的 Host/Origin 校验不能挡本机客户端。 */
async function checkMcpHttp() {
  const previous = process.env.GATEWAY_TOKEN;
  process.env.GATEWAY_TOKEN = "tok-mcp-http";
  const app = express();
  mountMcp(app, {
    skills,
    limiter: new RateLimiter(100),
    limitPerMin: 100,
  });
  const server = app.listen(0);
  const port = (server.address() as AddressInfo).port;
  const url = `http://127.0.0.1:${port}/mcp`;
  const body = JSON.stringify({ jsonrpc: "2.0", id: 1, method: "tools/list" });

  try {
    const unauth = await fetch(url, {
      method: "POST",
      headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
      body,
    });
    assert.equal(unauth.status, 401, "MCP 端点必须验 token");

    const ok = await fetch(url, {
      method: "POST",
      headers: {
        "content-type": "application/json",
        accept: "application/json, text/event-stream",
        authorization: "Bearer tok-mcp-http",
      },
      body,
    });
    const raw = await ok.text();
    assert.equal(ok.status, 200, `带 token 的 MCP 请求应该成功: ${raw}`);
    assert.match(raw, /summarize/, "HTTP 响应里应该有 skill 工具");
  } finally {
    server.closeAllConnections();
    server.close();
    if (previous === undefined) delete process.env.GATEWAY_TOKEN;
    else process.env.GATEWAY_TOKEN = previous;
  }
}

await checkMcpHttp();
console.log("smoke 通过: MCP HTTP 端点（Bearer 鉴权 + Host 校验）");
