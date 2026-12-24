# ADR-0011：微信小程序是独立客户端（不是 Flutter target），跨端共享契约而非代码

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`apps/<name>/miniprogram/`、`apps/<name>/contract/actions.json`、`kit/lib/src/contract/`、`scripts/verify_contract.py`、`scripts/ci.sh contract`

## 背景

同一个业务要跑在 Android / iOS / Desktop / Web / 微信小程序上。Flutter 本身覆盖前四个，
第五个是个麻烦：小程序没有浏览器环境，Flutter Web 的 CanvasKit / html 渲染器进不去；
小程序的 `WXWebAssembly` 没有 `import()`、没有 `fetch`，不能 JIT，wasm 内存约 1MB，
而且算进 2MB 的包体限制。更硬的一条是：小程序没有 Dart VM，`kit-agent`
（`dart_agent_core`）跑不起来——**agent 只能留在服务端**。

所以小程序不是「多一个 Flutter target」，它是**另一个客户端**。随之而来的真问题是：
两端各写一遍，行为和文案很快就会分叉（尤其「结果文案」这种最容易悄悄改的东西）。

## 决策

把小程序端当成**独立客户端**来实现，跨端共享的只有**契约**：

| 层 | 归谁 |
|---|---|
| 业务动作名 + 结果文案 | **共享** —— 写在 `apps/<name>/contract/actions.json` |
| 界面 | 各端自己（Flutter Widget / WXML） |
| 存储、网络 | 各端自己（Flutter 用 `kit` 的 `EntityStore`；小程序用 `wx.getStorageSync`） |
| 文案资源 | 各端自己（Flutter 走 `KitStrings`；小程序走 `miniprogram/i18n/`） |
| agent 底座 | **只有 Flutter 端**（小程序端不许引入 `kit-agent`） |

契约文件的每条样例形如
`{ "action": "add_todo", "input": { "title": "买牛奶" }, "expect": "已添加：买牛奶" }`：
动作名必须一模一样，`expect` 是结果文案里**必须包含**的片段。

各端各实现一份动作表，跑**同一批**样例：

- Flutter 端：`apps/<name>/lib/<name>_actions.dart`（`AsyncActionMap`），由 `kit/lib/src/contract/`
  的 `runAsyncActionSamples` 跑，`flutter test` 盯着；
- 小程序端：`apps/<name>/miniprogram/logic/actions.js`，`node --test` 跑，零依赖。

`scripts/ci.sh contract` 是这道门禁的入口，`scripts/verify_contract.py` 再从契约文件反查
各端动作表里是不是每个 action 都实现了——比单测更早发现问题（单测要等哪条样例先红）。

小程序端只有 `miniprogram/logic/storage.js` 认识 `wx`；业务逻辑（`store.js`）只认 `get`/`set`，
所以能在 node 里直接测。新端用 `python scripts/new_miniprogram.py <name>` 生成骨架。

## 后果

**得到什么**

- 行为和文案不会分叉：谁改了契约或某一端的实现，红的就是那一端，而不是上线后才发现。
- 小程序端包体和运行时都不背 Flutter 的包袱；agent 留在服务端 / Flutter 端。
- 界面各写各的，不用为了统一 UI 把两套渲染栈硬凑在一起。

**代价 / 限制**

- 业务逻辑在两端各实现一遍 —— 这是明知的重复。共享的是**契约**，不是代码；两端逻辑一旦多起来，重复成本要算进预算。
- 契约只覆盖「动作名 + 结果文案」，界面装饰文案（按钮上写什么）不在契约里，仍可能不一致。
- 契约只能钉住**能被样例表达**的行为。需要时序、需要用户交互才能观察的行为，样例表达不了就钉不住。

**什么时候该推翻这个决定**

如果同一个业务要在两端各实现一遍的成本开始压过收益（比如业务逻辑已经复杂到两端行为明显对不上），
正确的下一步不是「想办法共享 Dart 代码」，而是把契约从「动作名 + 文案片段」升级成
**可执行的输入输出协议**（更强的 schema、更丰富的样例类型），先把可验证的部分做大。
让小程序跑 Dart（wasm AOT）则需要先解决 2MB 包体和无 `fetch`/`import()` 的运行时限制，
那是另一个量级的工程，不在这条路上。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 把小程序做成 Flutter 的新 target / 复用同一份 Dart 代码 | 没有 Dart VM，`kit-agent` 跑不了；wasm 缺 `import()`/`fetch` 且要进 2MB 包体限制 |
| 小程序端直接调后端 API，不共享任何契约 | 后端就是新的分叉点：同一份业务逻辑在服务端再写一遍，且离线/弱网行为没法在本地钉住 |
| 契约只写动作名，不校验结果文案 | 动作名对齐了，文案照样能各说各话——而文案恰恰是最容易悄悄改、用户最能感知的那部分 |
| 契约只靠各端的单元测试，不留共享样例文件 | 两端各写自己的期望值，样例本身就会分叉，失去「同一批黄金样例」的意义 |
