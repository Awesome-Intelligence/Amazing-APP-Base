# demo 版本台账

底座示例 app（`apps/demo`）的对外构建台账。每次提 TestFlight / 商店构建前
先在这里登记一行，build 号只增不减；`pubspec.yaml` 的 `version: x.y.z+build`
与本表最新一行保持一致，应用内 `demoAppVersion`（`lib/main.dart`）同步 `x.y.z`。

| 版本 | build | 日期 | 渠道 | bundle id / applicationId | 显示名 | 状态 | 备注 |
|---|---|---|---|---|---|---|---|
| 1.0.0 | 1 | 2026-12-31 | TestFlight（准备中） | `com.awesomeintelligence.basekit` | Amazing-APP-Base | 代码准备 PR 待审 | 首个对外构建；ASC 建 app、签名、打包上传由 Mac 岗执行 |

## 规则

- 改版本三处一起改：`pubspec.yaml`、`lib/main.dart` 的 `demoAppVersion`、本表新增一行。
- 同一版本号下重提构建只涨 build 号；功能变化涨 `x.y.z`（语义化版本，见 `docs/RELEASING.md`）。
- 构建真正上传后回填状态（已上传 / 已过审 / 已发布）与日期，不删旧行。
