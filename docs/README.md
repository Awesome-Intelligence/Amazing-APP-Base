# 文档

> 仓库总入口在 [`README.md`](../README.md)。这里是**文档地图** —— 告诉你每份文档什么时候看。

---

## 先看这三份

| 文档 | 一句话 | 什么时候看 |
|---|---|---|
| [`GETTING-STARTED.md`](GETTING-STARTED.md) | **按角色的阅读路径** —— 别从头读 | 第一次来，不知道从哪下手 |
| [`DEMO.md`](DEMO.md) | demo 能做出什么，每个页签演示了底座的哪块机制 | 想看「这东西到底能做成什么产品」 |
| [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md) | **产品外壳契约** —— 底座给机制，不给业务 | 判断某个能力该不该进底座 |

---

## 四类文档

按**读者的意图**分，跟 Diátaxis 的思路一致（教程 / 怎么用 / 参考 / 为什么）：

### 教程 —— 我要开始做

| 文档 | 内容 |
|---|---|
| [`GETTING-STARTED.md`](GETTING-STARTED.md) | 按角色的阅读顺序 + 30 分钟时间表 |
| [`../CONTRIBUTING.md`](../CONTRIBUTING.md) | 加 app、加小程序端、加自己的一道门禁，各怎么操作 |
| [`../README.md`](../README.md)「快速开始」 | 跑起来 |

### 怎么用 —— 我在做一个具体的事

| 文档 | 内容 |
|---|---|
| [`ENVIRONMENT.md`](ENVIRONMENT.md) | 各端前置条件矩阵 + 症状对照根因 |
| [`LAYER-GUARD.md`](LAYER-GUARD.md) | **分工与回流规则** + 源码门禁（公开入口 / 业务词表 / 反依赖）+ 守卫缺口盘点 + 豁免清单 |
| [`UNIFIED-SHELL.md`](UNIFIED-SHELL.md) | **统一外壳入口 `KitShell`** + Trace 形态侧边栏/底部栏/搜索 + 旧入口迁移指南 + 门禁 R11 |
| [`../rules/CLAUDE.template.md`](../rules/CLAUDE.template.md) | 写代码的规范全文 |
| [`../rules/MULTI-CLIENT.md`](../rules/MULTI-CLIENT.md) | 小程序端怎么和 Flutter 端对齐 |
| [`../rules/SUBMODULES.md`](../rules/SUBMODULES.md) | `skills/` 的 submodule 怎么用 |
| [`../rules/GOOGLE_STYLE.md`](../rules/GOOGLE_STYLE.md) · [`../rules/COMPONENT_SPEC.md`](../rules/COMPONENT_SPEC.md) · [`../rules/FILE-SIZE.md`](../rules/FILE-SIZE.md) | 代码、组件、文件大小的具体规范 |
| [`RELEASING.md`](RELEASING.md) | 版本号、封版流程、fork 怎么对齐 |
| [`STORE-LAUNCH-CHECKLIST.md`](STORE-LAUNCH-CHECKLIST.md) | 商店上架可勾选清单（Google Play / App Store 踩坑） |
| [`IOS_THEME_ALIGNMENT_20261228.md`](IOS_THEME_ALIGNMENT_20261228.md) | iOS 27 / Liquid Glass 主题对齐审计：差距清单、已落地改动、未做大改评估 |
| [`EXPERIENCE_AUDIT_20270101.md`](EXPERIENCE_AUDIT_20270101.md) | 体验规范审计（2027-01-01）：浮层分类（Alert/Action Sheet/Menu/Sheet/Popover）、弹窗 iOS 化、导航/控件/无障碍、输入/标注/动效/布局流畅度、待拍板大改 |
| [`THEME_OPTIONS.md`](THEME_OPTIONS.md) | 主题开关配置 `ThemeOptions`：入口声明、每项默认值/回退/双端一致性、demo 实时预览 |
| [`AI_PROVIDERS.md`](AI_PROVIDERS.md) | 模型供应商接入：国内五家 + 自定义端点预设与核实来源、多凭据 `SecureKeyStore`、连接测试、设置页组件、合规提示 |
| [`PODCAST.md`](PODCAST.md) | 播客脚本契约：节目/逐句模型 + JSON 校验修复/拒绝口径 + 生成 prompt 模板（目标字数 5/10/15 分钟→1300/2600/3900）+ TTS 文本规范化 + 进度记忆 + 批 2/批 3 接线清单 |
| [`I18N.md`](I18N.md) | 多语言指南：底座 `KitStrings` 与 app 自有 `AppStrings` 类继承、`AppStringsScope` 泛型注入、加一门语言、数字/货币/相对时间/复数 helper、R10 硬编码门禁与存量清单、RTL 核查 |
| [`COMMON_CONTROLS.md`](COMMON_CONTROLS.md) | 通用控件补充：`KitIconButton` 无底色图标钮 / `KitBottomSheet` 半屏浮层 / `KitSwipeDelete` 左滑删除 / `KitRemovableChip` 可移除芯片 / 标注组件槽位 / 供应商面板自定义模型 |
| [`IOS26_RICH_TEXT_AND_SURFACES.md`](IOS26_RICH_TEXT_AND_SURFACES.md) | iOS 26 富文本 / 标注模型与锚定 / 批问契约 / 表面层级 / 11 档字阶 / 语义图标集 / 输入栏与空状态（A–G 回流） |
| [`DATA-FORMAT-CONTRACT.md`](DATA-FORMAT-CONTRACT.md) | 数据格式跨端契约：CRLF/BOM/转义、未知/私有字段保留、旧库迁移标记、恢复前自动备份与未实现项 |

### 参考 —— 我要查某个东西是什么

| 文档 | 内容 |
|---|---|
| [`../ARCHITECTURE.md`](../ARCHITECTURE.md) | 三块东西的边界、依赖方向、网关协议、数据层/UI 层目录 |
| [`../README.md`](../README.md) | 能力清单、门禁清单、provider 清单 |
| [`../FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md) | 哪些组件**故意没做**、为什么、想搬回来要做什么 |
| [`../CHANGELOG.md`](../CHANGELOG.md) | 改了什么、哪些是破坏性变更 |

### 为什么 —— 我想知道当初为什么这么选

| 文档 | 内容 |
|---|---|
| [`../rules/KIT-NOTES.md`](../rules/KIT-NOTES.md) | **边界与取舍** —— 接手底座的人必读 |
| [`adr/`](adr/README.md) | 18 篇架构决策记录：背景、决定、代价、备选方案 |
| [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md) | 三条准入判据 + 迁移进度表 + 反例 |

---

## ADR 是什么，为什么有它

仓库里有很多「为什么不那样做」的决定：为什么用 pub workspace 不用 melos、
为什么主题要 token 驱动、为什么平台能力不进底座、为什么门禁逻辑只在 `scripts/ci.sh`。
这些决定散在 `rules/KIT-NOTES.md` 的散文里 —— 能读懂，但**检索不到，也看不出一个决定的代价是什么**。

所以把它们单独记成 ADR（Architecture Decision Record，架构决策记录），
一篇一个决定，格式固定：

```markdown
# ADR-000N：<一句话标题>

- **状态**：已接受
- **日期**：
- **影响范围**：

## 背景          ← 当时遇到什么问题
## 决策          ← 定了什么
## 后果          ← 得到什么 / 代价是什么 / 什么情况下该被推翻
### 备选方案与为什么不选
```

**每篇都有「备选方案与为什么不选」** —— 这是 ADR 相对普通文档的唯一增量：
它不只说「我们选了什么」，还说「我们没选什么、为什么」。
下次有人要换掉这个决定时，这一节能告诉他要付出什么。

---

## 文档什么时候写

| 情况 | 写在哪 |
|---|---|
| 加了一个新能力 | `CHANGELOG.md` 的「未发布」段 + （是架构决定的话）一篇 ADR |
| 改了公开 API | `CHANGELOG.md` 的「变更（破坏性）」段，**必须写下游要怎么改** |
| 踩了个坑 | `rules/KIT-NOTES.md` 的「Flutter 踩坑记录」表 |
| 做了个取舍 | `rules/KIT-NOTES.md` 的一节 +（值得单独立 ADR 的）一篇 ADR |
| 判断某个能力该不该进底座 | `PRODUCT-SHELL.md` 第二节的判据 + 第三节的进度表 |
| 环境又踩了个新坑 | `ENVIRONMENT.md` 的症状表 |
| 改了文档 | 顺手把 `docs/README.md` 的表格补上 |

> 文档不是事后补的活。**改代码和改文档是同一件事的两面。**
