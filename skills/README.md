# Skills

## 组成

| 目录 | 来源 | 形式 |
|---|---|---|
| `android-skills/` | [android/skills](https://github.com/android/skills)（Google 官方） | **submodule** |
| `logo-design-skill/` | [kaankiziltug/logo-design-skill](https://github.com/kaankiziltug/logo-design-skill)（MIT） | **submodule** |
| `app-store-screenshots/` | [Forks-Awesome-Intelligence/app-store-screenshots](https://github.com/Forks-Awesome-Intelligence/app-store-screenshots) | **submodule** |
| `guizang-social-card-skill/` | [Forks-Awesome-Intelligence/guizang-social-card-skill](https://github.com/Forks-Awesome-Intelligence/guizang-social-card-skill) | **submodule** |
| `app-store-compliance/` | [mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance)（ORA 2.3） | **submodule** |
| `modern-web-guidance/` | [GoogleChrome/modern-web-guidance](https://github.com/GoogleChrome/modern-web-guidance)（Google Chrome 等，Apache-2.0） | **submodule** |
| `ponytail/` | [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)（MIT） | **submodule** |
| `ip-as-logo-skill/` | [s1dashu/ip-as-logo-skill](https://github.com/s1dashu/ip-as-logo-skill)（MIT） | **submodule** |

都是**上游仓库的镜像**，用 git submodule 挂进来 —— 上游更新了由 Dependabot 自动开 PR，
本仓库也不会被 1400+ 个 SVG 参考库撑大。

> ⚠️ **clone 本仓库必须带 `--recurse-submodules`**，否则这些目录是空的：
> ```bash
> git clone --recurse-submodules <本仓库地址> myapp
> ```
> 忘了就补一句 `git submodule update --init --recursive`。
>
> fork 模式的完整注意事项（pull 之后要再同步、别在子模块里改文件、怎么固定版本…）见
> **[`rules/SUBMODULES.md`](../rules/SUBMODULES.md)**。

要装进自己的项目，直接 `cp -r` 对应目录到 `.claude/skills/`（或 `.agents/skills/`）。

---

## android-skills（Google 官方）

`android-skills/` 是 Google 官方 [android/skills](https://github.com/android/skills) 的**完整镜像**
（当前 v1.0.21，36 个 skill / 451 个文件，含 LICENSE.txt）。每次新增 skill 不必再 clone，直接查本地这份。

| 分类 | 目录 | 主要内容 |
|---|---|---|
| 构建 | `build-system/agp/agp-9-upgrade` | AGP 9 升级（KSP/kapt、paparazzi、built-in Kotlin） |
| 构建 | `devtools/android-cli` | `android` CLI 的交互与 journey |
| Compose | `jetpack-compose/adaptive` | 自适应布局、`NavigationSuiteScaffold`、list-detail |
| Compose | `jetpack-compose/migration/migrate-xml-views-to-jetpack-compose` | XML 视图迁移到 Compose |
| Compose | `jetpack-compose/ink/ink-app-builder` `jetpack-compose/ink/ink-custom-brush-builder` | Ink 手写笔绘制 |
| Compose | `jetpack-compose/jetpack-compose-performance` | Compose 性能排查 |
| 导航 | `navigation/navigation-3` | Nav3：类型安全路由、**`recipes/animations.md`（转场钩子）**、scenes |
| 导航 | `navigation/navigation-event` | 导航事件 / 返回处理 |
| 系统 | `system/edge-to-edge` | 边到边、M3 组件安全区 |
| 系统 | `system/glance-canonical-layouts` `system/glance-appwidget-updates-and-memory` | Glance 桌面小组件 |
| 相机 | `camera/camerax` | CameraX 迁移与进阶（foldable / XR / wear） |
| 车机 | `cars/android-for-cars-parked-apps` | 停车状态下的应用可见性 |
| 设备 AI | `device-ai/appfunctions` `device-ai/ml-kit-genai-prompt-api` `device-ai/mlkit-agent-api` | 系统级 function calling、ML Kit GenAI / Agent API |
| 设备 AI | `device-ai/litert/litert-lm` `device-ai/litert/litert-runtime` | LiteRT 端上推理 |
| 身份 | `identity/restore-credentials` `identity/verified-email` | Passkey / Digital Credentials |
| 媒体 | `media/media3-cast-integration` | Media3 Cast |
| 性能 | `performance/r8-analyzer` `performance/anr-audit-and-fix` `profilers/android-profiler` | R8 规则分析、ANR 审计、Perfetto 抓取与解读 |
| 发布 | `play/*` | 政策洞察、Engage SDK、Billing 升级 |
| 测试 | `testing/testing-setup` | 测试脚手架、截图测试 |
| 安全 | `security/android-intent-security` `security/android-permissions-security` | Intent / 权限安全 |
| 大屏 | `tv/leanback-to-compose-tv-migration` | TV Compose（`androidx.tv.material3`） |
| 手表 | `wear/wear-compose-m3` `wear/wear-widgets` | **Wear OS M3**：组件样例、`TransformingLazyColumn`；手表小组件 |
| XR | `xr/display-glasses-with-jetpack-compose-glimmer` `xr/projected-hardware` | Glimmer（眼镜）、投屏硬件 |

> ⚠️ 上游 **2026-10-26 删掉了 `jetpack-compose/theming/styles`**（Styles API 那个 skill）。
> 同步到 v1.0.21 后本地就没有这份了 —— 仓库里提到它的说法已一并更正。
> 主题/动效以本仓库自己的 `rules/GOOGLE_STYLE.md` 和 `rules/COMPONENT_SPEC.md` 为准。

## logo-design-skill

从 brief 到成品 SVG 的**专业 logo / 品牌标识设计**流程。含 mark 类型选择（字标 / 字母组合 /
图形 / 抽象 / 徽章 / 吉祥物 / 组合）、SVG 几何构建与光学修正、配色与字体、
16px / 单色 / 反白 / 货架对比测试、客户提案、交付变体与品牌规范模板，
以及 1,400+ 真实 SVG 参考库（按类型 / 技法 / 行业分类，仅作结构研究，**勿抄袭**）与审计 / 导出脚本。

上游是个多 skill 仓库，**真正的 skill 在 `logo-design-skill/skills/logo-design/` 下**
（仓库根还有 `docs/` `evals/` `tests/` `tools/`）。拷到别的项目时
映射成 `.claude/skills/logo-design-skill/`。

`.workbuddy/skills/logo-design-skill/` 只是给本机 WorkBuddy 直接调用的镜像，
已被 `.gitignore` 排除；同步上游后重新拷一份即可。

## app-store-compliance（App Store Compliance Playbook）

App Store / Google Play **拒审模式知识库 + 提交前扫描守卫**：124 条拒审模式
（Apple / Play / 通用 / Web），每条带条款出处、严重程度和修法；113 条配了自动检测。
带 `PrivacyInfo.xcprivacy` 与 Data Safety 检查、监管截止日追踪，
以及给 AI 编码 agent 用的 `/app-store-audit` skill。

**和本项目很搭**：扫描器明确支持 Flutter（`pubspec.yaml` 检测 + `.dart` 解析 +
`flutter build ipa/appbundle/apk` 提交命令），本项目有 iOS / Android / Desktop / Web
四端产物，正好能在提审前跑一遍。

skill 本体在 `app-store-compliance/agent-os/skill/SKILL.md`，但它**依赖仓库里的
`data/`、`docs/`、`references/`、`scripts/`、`templates/`** —— 装到别的项目时不能只拷
`SKILL.md`。用上游安装器一次搞定：`bash skills/app-store-compliance/scripts/install.sh --tool <工具名>`
（会写 guard hook + 完整 skill 载荷；先 `--dry-run` 看它会写什么）。
只想手工扫描：`bash skills/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh "/path/to/app"`。

> ⚠️ **许可证不是 MIT**：全仓库（含 skill / 数据 / 脚本）走
> [OpenRoots Agent License 2.3](https://openroots.org/licenses/ora/2.3)，
> 个人 / 非营利 / 学校 / 政府，以及年营收 ≤ 2000 万美元的公司**免费且可商用**；
> 超过阈值只对超出部分收 0.5%（年封顶 25 万美元，自查自报）。
> 必须保留版权 / 许可署名；**不能把这套 playbook 本身当商品转售 / 重新打包** ——
> 放进自己更大的产品里用、给自己的客户用都允许。
> **AI 训练（含微调 / RAG / embedding / 评测）需单独 Compute 许可**，agent 读取执行不算。
> 无 sunset、无 fallback 许可； fork 出去的 app 若商业化，记得看这一条。

## modern-web-guidance（Google 官方）

Google Chrome 团队联合 Microsoft Edge / Mozilla / MDN 维护的**现代 Web 平台指南**：
277 个 Web 特性、214 篇可检索指南，覆盖 CSS 布局（`oklch` / container queries /
subgrid）、View Transitions、Popover / dialog / 锚点定位、表单校验、INP 性能、无障碍、
内置 AI 等。目的是把 agent 从训练数据里的老写法拽回原生平台能力。许可证 **Apache-2.0**。

**边界说清**：指南面向 HTML / CSS / 浏览器端 JS，对本项目 **Dart widget 不直接生效**；
用得上的是 `apps/demo/web/index.html`、以后 fork 出来的 Web 前端，
以及小程序里与浏览器一致的 JS 思路（小程序私有 API 不在此列）。别拿它来指导
Flutter 组件实现 —— 那边看 `rules/GOOGLE_STYLE.md` / `rules/COMPONENT_SPEC.md`。

skill 在 `modern-web-guidance/skills/modern-web-guidance/`，指南按分类放在同目录的
`guides/<category>/<id>.md`。上游 `SKILL.md` 的主流程依赖 `npx -y modern-web-guidance@latest
search|retrieve`（**Node 22+ 且要联网**）；离线或没 Node 时可以直接读子模块里的
`guides/`，内容是一样的，不需要装 CLI。装到别的项目用 `npx modern-web-guidance@latest install`，
或把整个 `skills/modern-web-guidance/` 拷到 `.claude/skills/modern-web-guidance/`。

## ponytail（AI 编码规则集）

[DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)，MIT。
核心是「像最懒的资深工程师一样写代码」：动手前先依次问「这功能该不该存在 →
项目里有没有 → 标准库/平台有没有 → 已有依赖有没有 → 一行能不能写完」，都不行才写最小实现。
边界写死：信任边界校验、防数据丢失的错误处理、安全、无障碍、用户明确要求的功能都不能为省代码砍掉。

**它不是单 skill 仓库**：规则本体在仓库根的 `AGENTS.md`，6 个 skill 在 `skills/`
（主 skill + `ponytail-review` 审过度设计 / `ponytail-audit` 全仓扫描 /
`ponytail-debt` 技术债台账 / `ponytail-gain` / `ponytail-help`）。上游还带了面向
Claude Code / Codex / Gemini / Copilot 等 13 种 agent 的插件适配和 hooks，
本仓库只镜像源码，不装插件。

装到别的项目的两条路（都在本地 checkout 里，不需要 npx / 联网）：

- 只装能力：把 `skills/ponytail/skills/` 下的 6 个目录拷到目标项目的 `.claude/skills/`
  （WorkBuddy 用 `.workbuddy/skills/`）；
- 常驻规则：把 `skills/ponytail/AGENTS.md` 拷到目标项目根，agent 每轮都会读到。

`lite/full/ultra/off` 模式切换靠上游 hooks 注入，**要 node 在非交互 shell 的 PATH 里**；
不装 hooks 时 skill 和 `AGENTS.md` 依然可用。完整适配表见上游 `INSTALL.md`。

## ip-as-logo-skill（IP 吉祥物头像）

[s1dashu/ip-as-logo-skill](https://github.com/s1dashu/ip-as-logo-skill)，MIT。
生成极简、圆润、可缩小到 32×32 仍可辨认的 IP 角色图：先给 3 个设计方向，确认后一次性出
6 张独立方图并原样交付（不筛图、不自动重试）；默认 4–7 个大几何形状、两个角色主色 +
一个纯背景色、角色从左下角探出占画面 85–95%。

**单 skill 仓库**：`SKILL.md` 在根目录，装的时候拷整包到 `.claude/skills/ip-as-logo/`
（WorkBuddy 用 `.workbuddy/skills/ip-as-logo/`；目录名按 frontmatter 不按仓库名），
`assets/` 一并带上。上游也提供 `npx skills@latest add s1dashu/ip-as-logo-skill`，
本仓库镜像是为了离线可读和跟随上游更新。

**用之前先确认图像模型**：优先 GPT Image 2，也支持 Seedance 5.0 Pro / Nano Banana Pro
（Gemini Image Pro）/ Nano Banana 2（Gemini Image Flash）。没有可用模型时 skill 会要求
启用或提供 key，**不会降级成 SVG**；换其他模型需用户明确同意。和
`logo-design-skill` 的区别：那个是 brief→SVG 的矢量 logo 流程，这个是直接出位图吉祥物。

---

## 关于「M3 规范要求」

Google 官方这套 skill **没有**一份「M3 动效/令牌要求清单」：

- 唯一沾边动效的是 `navigation/navigation-3/recipes/animations.md`，只讲 `NavDisplay` 的
  `transitionSpec` / `popTransitionSpec` / `predictivePopTransitionSpec` 三个钩子，示例全是
  `tween(1000)` 占位值，没有 M3 时长/缓动；
- 原来讲 Styles API 状态动画的 `jetpack-compose/theming/styles` 已被上游删除（2026-10-26）。

M3 动效要求的实际出处在本仓库自己这边：

- `kit/lib/src/theme/motion.dart` 的 `M3Motion` —— Duration / 曲线令牌，
  出处是 **M3 官方站** `m3.material.io/styles/motion/easing-and-duration/spring-specs`
- `rules/GOOGLE_STYLE.md` §动效 —— 落到代码的选型表
- `rules/COMPONENT_SPEC.md` §11 —— 上面那套令牌的转录表（Duration / 曲线 / 组件级转场 / 减动效）

> 组件尺寸不跟 M3 官方走 —— 本项目用的是 **Google 原生 App 风格**（按钮 48dp/12dp 等），
> 见 `rules/GOOGLE_STYLE.md` §组件规范。动效跟 M3 官方，尺寸跟 Google 原生 App，两套口径别混。

---

## 使用约定

写 Android 相关代码前，先看 skill 里有没有现成的：

- AGP 升级 → `android-skills/build-system/agp/agp-9-upgrade`
- Compose 自适应 → `android-skills/jetpack-compose/adaptive`
- XML 迁移 → `android-skills/jetpack-compose/migration/migrate-xml-views-to-jetpack-compose`
- Compose 性能 → `android-skills/jetpack-compose/jetpack-compose-performance`
- 导航 / 转场 → `android-skills/navigation/navigation-3`
- 边到边 → `android-skills/system/edge-to-edge`
- 设计 logo / 品牌标识（brief→SVG→规范） → `logo-design-skill`（需具备看图能力的模型，工作流会把草稿渲染成 PNG 自检）
- 准备提审 / 被拒审要修 / 查隐私清单与内购合规 → `app-store-compliance`（先跑 guard，再走人工清单；`CLEAR` 不等于审核通过）
- 手写 HTML / CSS / 浏览器端 JS（Web 入口、落地页、动画、表单、无障碍） → `modern-web-guidance`（先检索指南再写；Flutter widget 不适用）
- 写 / 改代码前想压掉过度设计，或审查现有 diff 里有没有多余抽象、wrapper、依赖 → `ponytail`（`ponytail-review` / `ponytail-audit`；别拿它砍校验、错误处理和安全措施）
- 要 IP 吉祥物 / 团队头像（位图角色，3 方向 → 6 张） → `ip-as-logo-skill`（需顶级图像模型；矢量 logo 走 `logo-design-skill`）

没有现成 skill 再自己实现 —— 别重复造轮子。

M3 相关的问题别翻 skill，直接查 `rules/GOOGLE_STYLE.md` / `rules/COMPONENT_SPEC.md` / `motion.dart`。

---

## 更新

| 想更新 | 怎么做 |
|---|---|
| 所有子模块 | **不用手动做** —— Dependabot 每周自动开 PR 挪指针，你 review 后合并即可 |
| 手动拉上游最新 | `git submodule update --remote skills/android-skills && git add skills/android-skills && git commit` |

**别在子模块目录里改文件** —— 改动存不下来，`git submodule update` 一跑就没了。
要改上游的内容，去上游仓库提 PR。详见 [`rules/SUBMODULES.md`](../rules/SUBMODULES.md)。
