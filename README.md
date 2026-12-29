# Flutter Skill APP（Android-Kit 底座）

**Flutter 底座** —— agent 应用的最小完整形态：**UI + skill + agent 循环 + 跨端契约**，
一套 Dart 代码跑 Android / iOS / Desktop / Web。

> 微信小程序端是**另一套纯 JS 客户端**（它没有 Dart VM，跑不了 agent），
> 与 Flutter 端共享的是**契约**而不是代码 —— 见「跨端契约」一节。

---

## 文档地图

第一次来别从头读 —— 按你的角色选：

| 我想… | 先读 |
|---|---|
| 搞懂这东西能做出什么产品 | [`docs/DEMO.md`](docs/DEMO.md) —— demo 走查，每个页签演示了底座的哪块机制 |
| 开始 fork 写自己的 app | [`docs/GETTING-STARTED.md`](docs/GETTING-STARTED.md) —— 按角色的阅读路径 + 30 分钟时间表 |
| 判断某个能力该不该进底座 | [`docs/PRODUCT-SHELL.md`](docs/PRODUCT-SHELL.md) —— 三条准入判据 + 迁移进度表 + 反例 |
| 配环境 / 排查构建报错 | [`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md) —— 各端前置条件矩阵 + 症状对照根因 |
| 知道当初为什么这么选 | [`docs/adr/`](docs/adr/) —— 18 篇架构决策记录 |
| 改底座 | [`rules/KIT-NOTES.md`](rules/KIT-NOTES.md) —— 边界与取舍 |
| 给 AI agent 派活 | [`CLAUDE.md`](CLAUDE.md) —— 根入口 |

完整索引见 [`docs/README.md`](docs/README.md)。

---

## 一句话架构

```
手机 app
┌────────────────────────────────────────────────┐
│  前端 (Widget)  →  skill (systemPrompt+工具)    │
│                        ↕                        │
│                  agent 循环 (dart_agent_core)   │
│                        ↓                        │
│              工具 = 本机能力（读写本地数据…）    │
└───────────────────┬────────────────────────────┘
                    │ 只有模型调用出网
                    ▼
        Anthropic API（或自建转发代理）
```

**数据不离开设备**：出去的只有对话文本和工具返回值；用户数据、工具执行都在端上。
架构细节见 **[`ARCHITECTURE.md`](ARCHITECTURE.md)**。

## 目录

```
Flutter Skill APP/
├── pubspec.yaml               pub workspace 根（一次 pub get 解析全部包）
├── kit/                       ← 底座（fork 不许改）UI 组件 + 数据层
├── kit-agent/                 ← 底座：agent 契约 + dart_agent_core 封装 + 网关
├── kit-membership/            ← 底座：会员/额度框架（纯 Dart，零依赖）
├── chat-demo/                 桌面对话 demo（验证 kit + agent 链路）
├── apps/
│   └── demo/                  ← 示例 app（fork 后你的 app 放 apps/<name>/）
│       ├── lib/               业务：TodoStore / TodoSkill / 页面 / UpdateGate
│       ├── contract/          actions.json —— 各端共享的契约
│       └── miniprogram/       微信小程序端（纯 JS，无 agent）
├── backend/                   agent 网关（TypeScript，可选；同时是 MCP Server）
├── scripts/ci.sh              所有门禁的唯一出处（CI 与本地同一份）
├── scripts/verify_*.py        契约对齐 / 分层检查 / 网关协议检查
├── docs/                      ← 文档地图：上手路径 / demo 走查 / 环境 / ADR
├── FLUTTER_MIGRATION.md       未迁组件清单（哪些组件故意没做、为什么）
├── CLAUDE.md                  ← AI agent 的根入口（先读哪几份 + 不许做什么）
└── .github/workflows/ci.yml   只声明「在什么环境跑哪道门禁」
```

## 快速开始

```bash
# 1. 装 Flutter（3.50+，Dart 3.14+）
# 2. 解析依赖（workspace 一次搞定）
flutter pub get

# 3. 跑示例 app
cd apps/demo && flutter run -d windows    # 或 chrome / android / ios

# 4. 桌面对话 demo（不联网、不花钱）
cd chat-demo && flutter run -d windows --dart-entrypoint-args --fake

# 5. 提交前跑门禁
bash scripts/ci.sh all
```

flutter 不在 PATH 时，脚本支持 `FLUTTER_BIN=/path/to/flutter`。

> **第一次摸底建议先跑第 4 步**（`chat-demo --fake`）：不联网、不花钱、不需要 API key，
> 能先把「前端 + skill + agent」这条链路跑通。
> 环境装不上 / 构建报错，查 [`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md)。

## 模型 / Provider

端上运行时（`local`）通过 `ModelProvider` 选协议栈，`dart_agent_core` 提供对应客户端：

| provider | 默认端点 | 凭据环境变量 | 覆盖 |
|---|---|---|---|
| `anthropic`（默认） | `https://api.anthropic.com` | `MODEL_API_KEY` / `ANTHROPIC_API_KEY` / `ANTHROPIC_AUTH_TOKEN` | Claude 全系，或 Anthropic 兼容代理 |
| `bedrock` | AWS Bedrock Runtime | `MODEL_REGION` / `MODEL_ACCESS_KEY_ID` / `MODEL_SECRET_ACCESS_KEY` | Bedrock 上的 Claude |
| `openai` | `https://api.openai.com` | `MODEL_API_KEY` / `OPENAI_API_KEY` | OpenAI Chat Completions |
| `openai-responses` | `https://api.openai.com` | `MODEL_API_KEY` / `OPENAI_API_KEY` | OpenAI Responses API |
| `openai-compatible` | 必须显式给 `MODEL_BASE_URL` | `MODEL_API_KEY` | DeepSeek / Qwen / Moonshot / vLLM / Ollama 等 |
| `gemini` | Google Generative AI | `MODEL_API_KEY` / `GEMINI_API_KEY` | Gemini |

skill 可单独写 `provider` / `model` 覆盖运行时配置；不写时用 provider 默认值
（Anthropic / Bedrock 默认 `claude-opus-5-5`；`openai` / `gemini` 等无默认模型，
必须显式给 `model`）。默认模型全项目统一在 `defaultModelId`，local / gateway / demo 不再各写各的。

```bash
# 例：端上接任意 OpenAI 兼容端点
cd chat-demo
MODEL_PROVIDER=openai-compatible \
MODEL_BASE_URL=https://your-host/v1 \
MODEL_API_KEY=... \
MODEL_NAME=your-model \
flutter run -d macos
```

网关（`gateway`）的 agent loop 跑在 `claude-agent-sdk` 上，provider 取
`anthropic` / `bedrock` / `compat`；`compat` 指 Anthropic 兼容代理，由代理负责把
OpenAI / Gemini 等模型转成 Claude 协议。skill 的 frontmatter 也能加 `provider` / `model`
按 skill 覆盖。配置见 `backend/.env.example`。

密钥一律走环境变量或服务端 env，**别写进仓库**。这里的「模型类型」指的是模型提供方 /
协议栈；图像、语音、向量等模态仍受 `AgentEvent` / `ToolOutput` 的 text-only 契约限制，
不在这轮改造范围内。

## 推送（可选配，全不配也不影响）

两条通道进来，最后都落到同一份站内消息（角标 + 消息中心），并弹一条系统通知：

| 通道 | 装什么 | 什么场景能收到 | 怎么配 |
|---|---|---|---|
| **ntfy**（[ntfy.sh](https://ntfy.sh) 或自建） | `kit` 里的 `NtfyClient`（纯 HTTP） | app 活着（web / 桌面 / 移动端都行） | `--dart-define=NTFY_SERVER=https://ntfy.sh --dart-define=NTFY_TOPIC=my-app`，可选 `NTFY_TOKEN` |
| **FCM**（Firebase Cloud Messaging） | `apps/demo` 引 `firebase_messaging` | app 被杀也能到（移动端） | `--dart-define=FIREBASE_API_KEY/APP_ID/SENDER_ID/PROJECT_ID` |

app 侧：

```bash
cd apps/demo && flutter run -d android \
  --dart-define=NTFY_SERVER=https://ntfy.sh \
  --dart-define=NTFY_TOPIC=my-app \
  --dart-define=GATEWAY_URL=http://127.0.0.1:8787 \
  --dart-define=GATEWAY_TOKEN=xxx
```

网关侧（`backend/`）：`NTFY_TOPIC`（+ 可选 `NTFY_TOKEN`）让助手回复推到 ntfy；
`FCM_PROJECT_ID` + `FCM_SERVICE_ACCOUNT_JSON`（服务账号 JSON 原文）让它推到 FCM。
客户端用 `POST /v1/devices` 登记 FCM token，网关从 `POST /v1/notify` 或带 `notify: true`
的调用里触发推送。凭据全走环境变量 / `--dart-define`，**不写进仓库**。

## 门禁

```bash
bash scripts/ci.sh all        # bootstrap + analyze + verify + test + contract + backend
bash scripts/ci.sh build      # 构建 demo（Web + Android debug）
bash scripts/ci.sh base-guard # 底座保护（fork 必跑）
```

| 门禁 | 查什么 |
|---|---|
| `bootstrap` | `pub get`（workspace 一次解析） |
| `analyze` | `dart analyze` / `flutter analyze`，**零 issue** 才算过 |
| `test` | 各包的单元测试 + widget 测试 |
| `contract` | 小程序端动作表跑 `contract/actions.json` |
| `verify` | 契约动作名与各端一致、底座不许反依赖 app、**分工门禁**（应用层只用公开入口 / 底座无业务词 / 底座不反依赖 app，见 [`docs/LAYER-GUARD.md`](docs/LAYER-GUARD.md)）、网关事件两端对得上、无硬编码密钥 |
| `backend` | 网关类型检查 + 冒烟（`backend/` 不在时自动跳过） |
| `base-guard` | 改动碰到 `kit/` 等底座路径就失败（fork 必跑） |
| `build` | 构建 demo（Web + Android debug） |

**门禁逻辑只写在 `scripts/ci.sh` 里**，workflow 只负责环境 —— fork 想加自己的门禁，
往 `scripts/checks/` 放个 `.sh` 就行，不用改 workflow（改了会跟上游冲突）。

## fork 模式

本仓库是**底座**：各 app fork（或 clone）本仓库，在 `apps/` 里长出自己的壳，
靠 `git pull upstream main` 跟进底座更新。

**唯一规矩：只新增、不改底座**（`kit/`、`kit-agent/`、`kit-membership/`、`chat-demo/`、
`scripts/ci.sh`、`.github/`、根 `pubspec.yaml`）。改了，pull 就冲突，更新链就断。
底座能力不够就回上游提 PR，别在下游打补丁。

加新 app：

```bash
cp -r apps/demo apps/myapp
# 改 apps/myapp/pubspec.yaml 的 name、lib/ 里的业务代码、contract/actions.json
# 改 apps/myapp/pubspec.yaml 加一行 resolution: workspace  ← 必须！
```

`resolution: workspace` 是 pub workspace 的硬要求：不写这行，根 `pubspec.yaml` 的
`apps/*` 不会把这个包纳入解析，`flutter pub get` 直接报错。

包清单**不用注册**：根 `pubspec.yaml` 用的是 `apps/*` 通配，`scripts/ci.sh` 也是扫
`apps/*/` —— 新建目录就完事。（`chat-demo` 单独列在根 `pubspec.yaml` 里，
因为它是桌面 demo，不是 app。）

## 业务只该出现在两个地方

| 位置 | 是什么 |
|---|---|
| `apps/<name>/lib/<X>Store.dart` | 业务数据 + 业务动作（校验、分支、结果文案都在这一层） |
| `apps/<name>/lib/<X>Skill.dart` | 业务 skill：人设（systemPrompt）+ 工具集，工具只单行透传给 Store |

**一份逻辑两处用**：UI 的「删」按钮和 agent 的 `delete_todo` 工具调的是**同一个**
`TodoStore.remove` —— 连结果文案都是同一句。这样 agent 删的和你删的，行为不会分叉。
规范原文见 `rules/CLAUDE.template.md` 的「逻辑 api 化」一节。

## 跨端契约

同一个业务跑在几个界面上（Android / iOS / Desktop / Web / 微信小程序）。
界面各写各的，只有「动作名 + 结果文案」是共享的 —— 那部分写成 `contract/actions.json`，
各端各实现一份动作表，再各跑同一批黄金样例：**谁改了行为或文案，红的就是谁**。

| 端 | 动作表 | 跑样例 |
|---|---|---|
| Flutter | `apps/<name>/lib/todo_actions.dart` | `flutter test`（`test/todo_contract_test.dart`） |
| 小程序 | `apps/<name>/miniprogram/logic/actions.js` | `node --test "apps/<name>/miniprogram/test/*.test.js"` |

完整规矩见 `rules/MULTI-CLIENT.md`。

## 会员 / 付费（`kit-membership/`）

可选模块，**平台无关**：框架只管「谁是会员、能用多少」，不管「钱怎么收」。

```
业务侧一张档位表（PlanCatalog）        各端 app 自己实现的通道（Play Billing / StoreKit）
        ↓                                            ↓
   MembershipManager ←── MembershipStore / UsageTracker（本地落盘）
        ↓
   业务动作：consume("ai") → Allowed / Blocked → 付费墙 → UpgradeSheet → purchase()
```

| 规矩 | 为什么 |
|---|---|
| 档位表写在代码里，不从服务器下发 | 下发的话额度上限能被随便改 |
| 会员资格只认**已验过签**的购买 | 没验签的购买等于送会员 |
| 过期 / 没验签 / 找不到档位 → 按免费档算 | 一个分支就够，不用到处判 |
| 额度用 `consume()` 扣，不自己加 | 扣了才知道超没超，扣超了不动计数 |
| 平台 SDK 不进这个模块 | 公共层不留计费 |

## 主题

token 驱动：`ThemeTokens`（颜色 + 扩展色 + 排版 + 圆角 + 标签色板）3 套底座预设
（Swiss / EInk / iOS 26），**一套组件**靠 `KitTheme.of(context)` 取当前 tokens。
**下游 App 只用底座主题**：在入口 `ThemeOptions` 里声明选用的底座风格与开关，不得自定义 tokens/色板（主题门禁强制，见 `docs/THEME_OPTIONS.md`）。
`KitAppShell` 一步给齐：预设风格 + 跟随系统深浅 + 简体/繁体/英/日四种语言切换。

### 主题选项（`ThemeOptions`）

下游在入口声明一次 `ThemeOptions`，即可逐项开/关主题特性；**默认值 = 当前默认主题行为**
（全部开启、无覆盖），不传的旧代码行为不变。Android / iOS 走同一份配置与回退。

| 选项 | 默认 | 关掉后的回退 | 双端一致 |
|---|---|---|---|
| `themeStyles` | 三套全开 | 设置页只列启用风格；当前风格被关则回退第一个启用风格 | 是 |
| `glassEffects` | `true` | 玻璃/毛玻璃/滚动边缘回退不透明实色（无 `BackdropFilter`） | 是（iOS 系统 Reduce Transparency 仍可叠加） |
| `glassBackdrop` | `true` | 不画 iOS 26 流光壁纸，用主题纯底色 | 是 |
| `paperTexture` | `true` | 不画电子纸网点 | 是 |
| `darkMode` | `true` | 强制浅色，隐藏深浅模式设置 | 是 |
| `brandFooter` | `true` | `BrandFooter` 不占位 | 是 |
| `accentColor` | `null`（主题预置） | 设回 `null` 回到风格强调色；设置后覆盖 `primary` / `onPrimary` | 是 |
| `roundedCorners` | `true` | 全局圆角与胶囊改直角 | 是 |
| `fontScaling` | `true` | 固定 `TextScaler.noScaling`（文字与图标不随系统放大） | 是 |
| `animations` | `true` | 强制减动效（与 `reducedMotion` 设置取或） | 是 |
| `sfSymbols` | `true` | iOS 26 回退基础 Material 图标；其它主题不受影响 | 仅 iOS 26 风格，Android 不退步 |

```dart
const myThemeOptions = ThemeOptions(
  glassEffects: false,
  brandFooter: false,
  accentColor: Color(0xFF00695C),
);
KitAppShell(settings: settings, themeOptions: myThemeOptions, home: HomePage());
```

用法、每项回退与待拍板清单见 [`docs/THEME_OPTIONS.md`](docs/THEME_OPTIONS.md)；
demo 可在「设置 → 主题选项」逐项拨动实时预览。

## 首次启动引导（onboarding）

两种形态，按场景选（这是 Apple HIG 的思路：理想情况用户用着就懂，引导是补救）：

- **半屏 sheet**（`FeatureIntroSheet`，**推荐**）：主界面照常显示，从底部弹一张欢迎页——
  可选居中的 App 图标 + 左对齐大标题 + 几条「图标组 / 粗体标题 / 灰色说明」+ 底部胶囊「继续」。
  仿 iOS 提醒事项 / 密码 App 首次打开那张，点按钮或下滑都能关。适合首次启动的轻量介绍、
  版本更新后的 What's New。图标位传 `appIcon` 就有（密码 App 那种），不传就是提醒事项那种。
- **全屏分页**（`OnboardingFlow`）：全屏几页 + 跳过 + 圆点 +「继续 / 开始使用」。
  只在用户必须认真读几页、或还没进过主界面时用。

底座只给**流程与样式**，介绍什么内容由 app 决定。

```dart
// 半屏 sheet（demo 的用法，见 apps/demo/lib/onboarding/onboarding_gate.dart）
OnboardingGate(
  store: store.onboarding,   // 真机用 StorageBackedOnboardingStore + 文件 backend
  appIcon: myAppIcon,        // 可选：标题上方的 App 图标；不传就没有这一行
  title: '欢迎使用待办助手',
  items: [
    FeatureIntroItem(
      icons: [Icons.checklist_rounded, Icons.edit_note_rounded], // 1 个单图标，2 个并排，4 个 2x2
      title: '快速创建待办',
      description: '说一句话、问问助手，都能记成待办。',
      tintColor: Color(0xFF34C759), // 图标颜色由 app 给，底座不硬编码
    ),
    // ... 一般 3–5 条，多了要滚
  ],
  version: appVersion,       // 换版本 = 大版本更新后再介绍一次
  child: HomeShell(...),     // 主界面从第一帧就在，sheet 叠在它上面
)
```

- **分层**：完成状态在 `kit.dart`（纯 Dart，`OnboardingStore`）；两种 UI 都在 `kit_ui.dart`。
- **按版本记**：`OnboardingState.completedVersion`；传空版本则「看过一次永久完成」。
- **关闭即看过**：点按钮 / 下滑 / 点遮罩都关闭 sheet，future 完成后统一写盘。
- **重新查看**：设置页再调一次 `FeatureIntroSheet.show(...)` 即可，不改完成标记。
- **跨端**：状态 store 可替换（Web 用内存、移动端用文件），UI 只有一套，跟随主题/四种语言/减动效。

## 品牌页脚（设置页「关于」区）

`BrandFooter`（`kit_ui.dart`）是设置页底部的公司品牌区：可选 App logo / 名称 / 版本号，
下方默认展示公司 Awesome Intelligence logo（kit 打包的透明底 PNG，
`assets/brand/AwesomeIntelligenceLogo-light.png` / `-dark.png`），
放在白底圆角衬底里，深浅模式都可读（版式对齐 Trace iOS 设置页「关于」）；
点击调用 app 注入的 `onOpenWebsite` 打开默认官网 `https://awesomeintelligence.top`。

新 app 在设置页的 `extraSections` 末尾加「关于」分组 + `BrandFooter` 即可（范例见
`apps/demo/lib/settings/demo_settings_page.dart`）：

```dart
SettingsSectionHeader(title: strings.about),
BrandFooter(
  appName: '我的应用',
  appLogo: myAppLogo,          // 可选，任意 Widget（限制在 64×64 内）
  version: appVersion,
  showBrandLogo: true,         // 默认 true；false 时只留 brandName 文字字标
  // 平台跳转归 app 层：kit 不引 url_launcher，由 app 用已有实现注入
  onOpenWebsite: (url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
),
```

公司 logo 放进永远白底的圆角衬底，所以用浅色版资产（深色版留给下游在深色底上单独复用）；
`showBrandLogo: false` 时退回 `brandName` 的原生文字字标（白底圆角、黑字），
中英繁日文案走 `KitStrings`；`brandName` / `websiteUrl` 可覆盖，
不传 `onOpenWebsite` 时只展示不响应点击。`ThemeOptions.brandFooter: false` 时整块返回空 widget 不占位。

## 产品外壳契约（底座给机制，不给业务）

底座不只是「一组通用零件」。这一层是**产品机制**：从 iOS 版 Trace 的产品经验里
剥出来的、每个 agent app 都会遇到的那几件事。底座给机制，业务自己填内容。

> 这一层的完整规范 —— **三条准入判据、iOS Trace 能力的迁移进度表、哪些不该进底座的反例** ——
> 见 [`docs/PRODUCT-SHELL.md`](docs/PRODUCT-SHELL.md)。

| 机制 | 底座给什么 | app 放什么 |
|---|---|---|
| **写操作一律有结果、有退路** | `ActionResult`（一句话结果 + 撤销令牌）、`UndoRegistry`（撤销登记表）、`showUndoableResult`（提示条接撤销） | 数据层返回 `ActionResult`；破坏性写操作登记一条撤销 |
| **今日摘要是「一份」答案** | `BriefEntry` / `TodayBrief`（口径）、`todayBriefText`（那句话的唯一出处）、`TodayBriefCard` | 把自己的条目映射成 `BriefEntry` |
| **捕获只有一条路** | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`（本地优先、模型兜底） | 解析规则与业务 `kind` |
| **信任阶梯** | `AIConsentGate`（上云前必须过）、`FakeAgentRuntime`（离线可用） | 哪些输入允许上云 |

三条边界：

- **底座不规定业务类型**：`CaptureIntent.kind` 由 app 定，底座不写「提醒 / 清单 / 笔记」这种词；
- **平台能力仍归 app 层**：语音采集、OCR、Widget、锁屏实时活动、定位，底座只留契约接缝；
- **各入口共用同一句**：通知、小组件、锁屏、聊天首屏都调 `todayBriefText`，谁都不自己拼一遍。

## 特性

| | 本仓库 |
|---|---|
| UI | Flutter Widget，一套组件 + 3 套底座预设主题 tokens（下游只用底座主题，`ThemeOptions` 声明开关） |
| agent 底座 | `dart_agent_core`（本机运行）+ 可选 TS 网关（同时暴露 MCP Server） |
| 多包管理 | **pub workspace**（根 `pubspec.yaml` 一次解析全部包） |
| 平台 | Android / iOS / Desktop / **Web** |
| 主题 | **token 驱动**（一套组件） |
| 门禁 | analyze / test / contract / verify / base-guard |

`backend/`（TypeScript 网关）与小程序端（JS）两端直接复用。

**鲁棒性工具**（从 iOS 版沉淀过来）：`kit/` 的 `SafeNumber`（NaN / 越界防护）、
`MarkdownPlainText`（去壳再截断）、`LocalizedSort`（自然序 / 假名五十音 /
可注入汉字比较器）、`KitLog`、`AppDeepLink`、`ReminderSchedule`；`kit_io.dart`
的 `ZipArchive` + `MarkdownBackupService`（ZIP 备份 / 恢复前先备份）；
`kit-agent` 的 `AIOutputCleaner` + `AIConsentGate`；`kit_ui.dart` 的
`showUndoableActionToast`（全局撤销提示，浮在 sheet 之上）。demo 里删除待办的
「撤销」和设置页的「每日提醒」就是实际用法。

**哪些组件没做、为什么** 见 [`FLUTTER_MIGRATION.md`](FLUTTER_MIGRATION.md)。

## 许可

见 [LICENSE](LICENSE)。
