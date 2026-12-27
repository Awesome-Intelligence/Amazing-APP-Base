# 环境 —— 装什么、跑哪道门禁

> 这份文档只回答两个问题：**我要跑某个端，先装什么**；**我撞上某个报错，是哪堵墙挡住了我**。
> 装了之后跑哪道门禁 —— 看 [`../CONTRIBUTING.md`](../CONTRIBUTING.md)「质量门禁」。
> 版本号从哪儿来 —— 看这份文档的「版本要求表」里的「出处」列，每个都有具体文件。

---

## 一句话

**装 Flutter 3.50+（带 Dart 3.14+）→ 在仓库根跑 `flutter pub get` → `bash scripts/ci.sh all` 就有九成的事能做了。**
剩下的端（iOS / 微信小程序 / 网关）各有一两个额外的坑，在下面的矩阵里查。

---

## 版本要求表

「出处」列是仓库里真实写着这个版本号的文件。仓库没写的地方，写「仓库未约束」。

| 工具 | 要求 | 出处 |
|---|---|---|
| Flutter | **3.50+** | `README.md`「快速开始」第 1 步写「装 Flutter（3.50+）」；CI 固定装 `3.50.0`（`.github/workflows/ci.yml` 的 `flutter-version`） |
| Dart | **3.14+** | 根 `pubspec.yaml` 的 `environment: sdk: ^3.14.0`（各包同样是 `^3.14.0`）；`pubspec.lock` 的 `sdks: dart: ">=3.14.0 <4.0.0"` |
| Flutter（解析后的下限） | **>= 3.47.0** | `pubspec.lock` 的 `sdks: flutter: ">=3.47.0"`。这是依赖包自己要求的下限；**你要跑这个仓库，请按 3.50 装**（`material.dart` 从 3.47 起拆到独立包 `material_ui`，见 `apps/demo/pubspec.yaml` 注释） |
| Node.js | **CI 用 22**；小程序端测试 **18+ 就行** | `.github/workflows/ci.yml` 的 `node-version: "22"`；`backend/package.json` **没有** `engines` 字段（仓库未约束）；`scripts/ci.sh` 的 contract 分支自己写「有 node 18+ 就能跑」 |
| Python | **3.12**（CI 用） | `.github/workflows/ci.yml` 的 `python-version: "3.12"`。`scripts/ci.sh` 的 verify 分支找 `python3` 或 `python`，**找不到就跳过**（不报错）—— 所以本机 python 老一点也能过，只是别指望它真的检查了 |
| JDK | **17** | `.github/workflows/ci.yml` 的 `java-version: "17"`；`apps/demo/android/app/build.gradle.kts` 的 `sourceCompatibility/targetCompatibility = VERSION_17`；`.github/workflows/release.yml` 的 `JAVA_VERSION: '17'` |
| Android SDK | `compileSdk = 37`（**不是默认值**） | `apps/demo/android/app/build.gradle.kts` 的 `compileSdk = 37`。原因写在同文件的注释里：`flutter_local_notifications` 23 要 compileSdk 37，低了 AAR 元数据会拦。Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20 也在这套文件里定死 |
| Xcode | **仓库未约束版本**；要求是「完整版 Xcode，不是 Command Line Tools」 | 版本号仓库里没有；要求来自 `CONTRIBUTING.md`「本地跑 iOS 构建」第 2 条。iOS 部署目标 **15.0**（`apps/demo/ios/Runner.xcodeproj/project.pbxproj` 的 `IPHONEOS_DEPLOYMENT_TARGET`） |
| CocoaPods | **iOS 必需**；本机装的是 **1.15.2**（gem 装在 `~/.gem/ruby/2.6.0/bin`，**默认不在 PATH**，得自己 export；Flutter 建议 1.16.2+，本仓库照 1.15.2 能跑） | `apps/demo/ios/Podfile` 存在：`flutter_tencent_map`（腾讯地图）只有 podspec、没有 Package.swift，必须经 CocoaPods 安装；其余插件仍走 Swift Package Manager（`FlutterGeneratedPluginSwiftPackage`），两者并存。`Podfile` 和 `Podfile.lock` **进版本库**（本机这两个文件当时是未跟踪状态） |
| Git | 支持 submodule 的版本即可 | `.gitmodules` 里 8 个 submodule |

> **Windows 说明**：仓库里对 Windows 只体现了「flutter 可能装在 `D:\flutter`」（`scripts/ci.sh` 的 `find_flutter` 会找 `/d/flutter/bin/flutter.bat`）。
> 其余（Visual Studio 的 C++ 桌面工作负载等）**仓库未约束**，需要你自己按 Flutter 官方要求装。

---

## 按端的前置矩阵

「依赖谁的产物」这一列说的是**这条命令需要谁先把东西生成出来** —— 顺序错了就会报一堆看不懂的错。

| 目标端 | 需要装什么 | 命令 | 依赖谁的产物 | 备注 |
|---|---|---|---|---|
| **Flutter 桌面 · macOS** | Flutter 3.50+；完整版 Xcode | `cd apps/demo && flutter run -d macos` | 根 `flutter pub get` | iOS/macOS 端都吃「完整版 Xcode」这堵墙，理由见症状表 |
| **Flutter 桌面 · Windows** | Flutter 3.50+；Visual Studio（C++ 桌面工作负载）；Windows 10/11 | `cd apps/demo && flutter run -d windows` | 根 `flutter pub get` | 仓库未约束 VS 版本；`scripts/ci.sh` 会自动找 `D:\flutter`、`C:\flutter`、`%USERPROFILE%\flutter` |
| **Flutter 桌面 · Linux** | Flutter 3.50+；`clang cmake ninja-build libgtk-3-dev` | `cd apps/demo && flutter run -d linux` | 根 `flutter pub get` | 那四个包是 `.github/workflows/release.yml` 的 `desktop-linux` job 里 `apt-get install` 的 —— 本地照抄即可 |
| **Web** | Flutter 3.50+；Chrome | `cd apps/demo && flutter run -d chrome` | 根 `flutter pub get` | `scripts/ci.sh build` 跑的是 `flutter build web --release` |
| **Android** | Flutter 3.50+；Android SDK（要能装 **API 37** 平台）；JDK 17 | `cd apps/demo && flutter run -d android` | 根 `flutter pub get` | `flutter build apk --debug` 需要 SDK；`scripts/ci.sh build` 遇到「本机没装 Android SDK」会**跳过**而不是失败 |
| **iOS** | macOS；**完整版 Xcode**（不能是 Command Line Tools）；**CocoaPods**；GitHub 走代理 | `cd apps/demo && flutter run -d ios` | 根 `flutter pub get`；`cd apps/demo/ios && pod install`；再跑 `bash scripts/ios-build-dir.sh` | 三个坑互相挡着，见症状表。仓库在 `~/Documents`（iCloud）下时**必须**跑 `scripts/ios-build-dir.sh`；新增/升级原生插件后要重跑 `pod install` |
| **微信小程序** | Node.js 18+；**微信开发者工具**（预览时） | 测试：`node --test "apps/demo/miniprogram/test/*.test.js"`；预览：开发者工具导入 `apps/demo/miniprogram/` 目录 | 无 —— 纯 JS，零依赖 | 小程序端**没有 Dart VM**，跑不了 agent，只实现动作表。它靠 `apps/demo/contract/actions.json` 这份共享契约跟 Flutter 端对齐 |
| **backend 网关（TypeScript）** | Node.js（CI 用 22） | `cd backend && npm ci && npm run smoke`（不花钱的冒烟）/ `npm run dev`（起在 8787 端口） | `backend/package-lock.json` | 可选组件。要真调模型先 `cp .env.example .env` 填 `ANTHROPIC_API_KEY`。门禁入口：`bash scripts/ci.sh backend` |
| **chat-demo 假运行时** | Flutter 3.50+；桌面端工具链 | `cd chat-demo && flutter run -d macos --dart-entrypoint-args --fake` | 根 `flutter pub get` | `--fake` 走本地假运行时：**不联网、不花钱、不需要 key**（`chat-demo/lib/main.dart`）。要验证真实 agent 链路再配 `MODEL_API_KEY` |

### 三条贯穿所有端的规矩

| 规矩 | 为什么 | 补救命令 |
|---|---|---|
| **在仓库根跑 `flutter pub get`** | 这是 pub workspace（根 `pubspec.yaml` 的 `workspace:`），一次解析全部包。**进子包单独跑会报 "included in the workspace"** | `cd <仓库根> && flutter pub get` |
| **新加的 app 必须写 `resolution: workspace`** | 不写这行，根 `pubspec.yaml` 的 `apps/*` 通配就不会把它纳入解析，`flutter pub get` 直接报错 | 在 `apps/<name>/pubspec.yaml` 加一行 `resolution: workspace` |
| **clone 要带 `--recurse-submodules`** | `skills/` 下 8 个第三方 skill 是 git submodule，忘了拉就是**空目录**，而且 `git status` **不报错** | `git submodule update --init --recursive` |

---

## 症状 → 根因对照表

**每条给一条能直接粘贴的命令。** 命令给不出来的地方（要 sudo、要装软件），写清楚要做什么。

| 症状 | 最可能的根因 | 怎么确认 | 怎么修 |
|---|---|---|---|
| iOS 报 `GeneratedPluginRegistrant.m:... Module 'flutter_tencent_map' not found` | **workspace 里没有 Pods 项目**。`flutter_tencent_map` 只走 CocoaPods，它的 `flutter_tencent_map.framework` 得由 `apps/demo/ios/Pods/Pods.xcodeproj` 编出来；`pod install` 没跑成功（`pod` 不在 PATH）或 `Runner.xcworkspace` 被 `git checkout` 打回，`Pods/Pods.xcodeproj` 就不在 workspace 里 → framework 从没编译 → `@import` 找不到模块 | `command -v pod; grep -c "Pods/Pods.xcodeproj" apps/demo/ios/Runner.xcworkspace/contents.xcworkspacedata`（要输出 `1`）；`ls apps/demo/ios/Pods/Target\ Support\ Files/Pods-Runner/Pods-Runner.debug.xcconfig` | ① `export PATH="$HOME/.gem/ruby/2.6.0/bin:$PATH"`（gem 装的 CocoaPods 默认不进 PATH）→ `cd apps/demo/ios && pod install` → 确认 workspace 里有 `Pods/Pods.xcodeproj` → 再 `flutter build ios`；② 用 **xcworkspace**（不是 xcodeproj）打开工程。Podfile 已固定静态链接并把 `Tencent-MapSDK` 锁到 6.13.2，避免 6.15.x 漏声明 `Tencent-MapFoundation` 导致 `QMapFoundationVersion.h` 找不到。⚠️ `Runner.xcworkspace/contents.xcworkspacedata` **是进版本库的**，别 `git checkout` 它 —— 打回没有 Pods 的旧版就复现这个错 |
| iOS 报 `Missing package product 'FlutterGeneratedPluginSwiftPackage'` | **这是表象，不是根因。** 根因在环境，三个坑互相挡着，只暴露出最外面那层：① 编译产物在 iCloud Drive 里；② 系统默认 Xcode 指向 Command Line Tools；③ GitHub 没走代理 | `bash scripts/ios-build-dir.sh --check` && `xcode-select -p` && `xcode-select -p | grep -q "Xcode.app" && echo OK` | 按顺序来：`bash scripts/ios-build-dir.sh` → `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer` → `git config --global http.https://github.com.proxy http://127.0.0.1:7897`。另外确认 `flutter pub get` 跑过 —— 那个 SPM 包在 `apps/demo/ios/Flutter/ephemeral/` 下（被 gitignore），是 Flutter 生成的，不生成就找不到 |
| iOS 报 `SDK "iphonesimulator" cannot be located` | 系统默认 Xcode 指向的是 **Command Line Tools**（不含 iOS 模拟器 SDK）。Flutter 跑第三方库的编译脚本时会清空环境变量（为了构建可复现），`DEVELOPER_DIR` 也就没了，脚本只能问系统「默认 Xcode 在哪」 | `xcode-select -p` | `sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer` |
| iOS 报 `Failed to codesign ... resource fork, Finder information, or similar detritus not allowed` | 编译产物待在 **iCloud Drive** 里。iCloud 给目录挂 `com.apple.FinderInfo` 标记，codesign 看到就拒绝签名。这标记**删不掉**（`xattr -d` 返回 0，几秒后 iCloud 又加回来） | `xattr -l apps/demo/build 2>/dev/null`（有输出就是中了） | `bash scripts/ios-build-dir.sh`（把 `apps/demo/build` 指向 iCloud 之外）。注意：`flutter clean` 会把软链一起删掉，**clean 之后要再跑一次这个脚本** |
| `skills/` 下某个目录是空的，但 `git status` 不报错 | clone 时没带 `--recurse-submodules`。空目录是**静默故障**：`cp -r` 拷空目录不报错，装出去的项目一个 skill 都没有 | `git submodule status` —— 输出前面是 `-` 就是没初始化 | `git submodule update --init --recursive` |
| `git pull upstream main` 之后子模块内容还是旧的 | `pull` 只更新指针，不拉内容 | `git submodule status` —— 输出前面是 `+` 就是和指针不一致 | `git submodule update --init --recursive` |
| `flutter pub get` 报「这个包已经包含在 workspace 里」之类的 workspace 错误 | 在**子包目录**里跑了 `flutter pub get`。这是 pub workspace，依赖在根一次解析完 | `pwd` —— 看当前目录是不是 `apps/<name>/` 或 `kit/` | `cd <仓库根> && flutter pub get` |
| `flutter pub get` 报「这个包没有被 workspace 解析」 | 新加的 app 缺 `resolution: workspace`，根 `pubspec.yaml` 的 `apps/*` 通配匹配不到它 | `grep resolution apps/<name>/pubspec.yaml` | 在 `apps/<name>/pubspec.yaml` 加一行 `resolution: workspace` |
| `flutter pub get` 卡住 / 连不上 pub.dev | pub **不读 macOS 的系统代理设置**，走的是环境变量。换镜像用 `PUB_HOSTED_URL`（仓库未写这块，是 pub 的通用机制） | `echo "$PUB_HOSTED_URL"` | `export PUB_HOSTED_URL=https://pub.flutter-io.cn`（或你自己的内网镜像）；走通用代理用 `export https_proxy=http://127.0.0.1:7897` |
| Xcode 拉 firebase-ios-sdk（约 1GB）超时失败 | **git 不读 macOS 的系统代理设置**（`CONTRIBUTING.md` 明确写了这条）。系统代理开着，git 照样直连 | `git config --global --get http.https://github.com.proxy` | `git config --global http.https://github.com.proxy http://127.0.0.1:7897`（只对 github.com 生效，其他远端照旧直连） |
| `node --test test/` 报 0 个测试 | node 的 `--test` **在老版本上不认目录**，要 glob（`rules/KIT-NOTES.md` 踩坑表里记着这条）。新版本 node 支持目录了，但仓库统一用 glob 写法（`scripts/ci.sh` 的 contract 分支就是 `"$d/test/*.test.js"`），跟着用最稳 | `ls apps/demo/miniprogram/test/` | `node --test "apps/demo/miniprogram/test/*.test.js"` |
| 跑 `bash scripts/ci.sh all` 直接退出，说找不到 flutter | flutter 不在 PATH 里（`scripts/ci.sh` 的 `find_flutter` 只找 `$FLUTTER_BIN`、PATH、`/d/flutter`、`/c/flutter`、`$HOME/flutter`） | `command -v flutter` | `export FLUTTER_BIN=/path/to/flutter/bin/flutter` |
| `bash scripts/ci.sh verify` 一路「跳过」，什么都没查 | 本机没有 `python`/`python3`。`scripts/ci.sh` 找不到就**跳过**（不是失败）—— 静默打勾比没有门禁更糟 | `command -v python3` | 装 python，或用 `python3` 软链到 PATH 里 |
| Android 构建报 AAR 元数据不匹配 / compileSdk 相关错 | `flutter_local_notifications` 23 要 **compileSdk 37**，Flutter 默认给 36，仓库已显式抬到 37 | `grep compileSdk apps/demo/android/app/build.gradle.kts` | 装 Android SDK Platform 37（或改仓库里那行 —— 但它是 app 目录，fork 下游可以改） |
| `scripts/checks/submodules.sh` 门禁红 | 子模块目录是空的（同上第一条） | `bash scripts/checks/submodules.sh` | `git submodule update --init --recursive` |

> **表里没有的报错**：先跑 `bash scripts/ci.sh all`，它把每道门禁分开跑并打印失败的是哪一道。
> 门禁逻辑全在 `scripts/ci.sh`，CI 和本地跑的是同一份 —— 所以本地红了 CI 也会红。

---

## CI 与本地的关系

### 本地跑哪几道 = CI 跑了什么

CI（`.github/workflows/ci.yml`）有 5 个 job，每个 job 调的都是 `scripts/ci.sh` 的子命令：

| CI job | 跑的命令 | 环境 | 本地等价 |
|---|---|---|---|
| **Verify (scripts)** | `bash scripts/ci.sh verify` + `bash scripts/ci.sh contract` | ubuntu；Python 3.12；Node 22；**checkout 带 `submodules: true`** | `bash scripts/ci.sh verify` && `bash scripts/ci.sh contract` |
| **Analyze** | `bash scripts/ci.sh bootstrap` + `analyze` | ubuntu；Flutter 3.50.0 | `bash scripts/ci.sh bootstrap` && `analyze` |
| **Test** | `bash scripts/ci.sh bootstrap` + `test` | ubuntu；Flutter 3.50.0 | 同上，把 `analyze` 换成 `test` |
| **Backend (gateway)** | `npm ci`（`backend/`）+ `bash scripts/ci.sh backend` | ubuntu；Node 22；npm 带 cache | `cd backend && npm ci` && `bash scripts/ci.sh backend` |
| **Build (web + android)** | `bash scripts/ci.sh bootstrap` + `build` | ubuntu；**JDK 17**；Flutter 3.50.0 | `bash scripts/ci.sh build`（**不在 `all` 里**） |

**所以本地跑 `bash scripts/ci.sh all` 覆盖了 CI 的 verify / analyze / test / contract / backend 五项** ——
`all` = `bootstrap + analyze + verify + test + contract + backend`（见 `scripts/ci.sh` 入口的 `all` 分支）。
**CI 唯一多出来的一道是 `build`**（web + Android debug），它要 JDK 17 和 Android SDK，本机不一定有，所以没塞进 `all`。

### CI 上多做了什么（本地文档没写的那部分）

这些是读 `.github/workflows/` 才发现的，跟本地文档里的说法有出入或压根没提：

| CI 多做的 | 在哪 | 为什么本地看不到 |
|---|---|---|
| **底座保护门禁在另一个 workflow 里** —— `base-guard.yml`，用 `pull_request_target` 触发，永远取 base 分支的版本，fork 改不动它。它还多一个 `guard-self` job：本仓库自己（是个 fork）里的 PR 也要按上游的底座清单来查 | `.github/workflows/base-guard.yml` | `CONTRIBUTING.md` 只说了本地跑 `bash scripts/ci.sh base-guard`，没说 CI 上它在**另一个文件**、用**另一种触发方式**。`ci.sh all` 里也**没有**它（上游自己改底座是正常的，塞进 `all` 会天天误报） |
| **发布 workflow 跑本地文档完全没提的三个端**：Linux 桌面（要 `apt-get install clang cmake ninja-build libgtk-3-dev`）、macOS 桌面（`flutter build macos --release` + `ditto` 打包）、iOS（`flutter build ios --release --no-codesign`） | `.github/workflows/release.yml` | `README.md` 的门禁表只列了 `ci.sh` 的子命令，看不到 release 侧的构建矩阵 |
| **iOS 在 CI 上是 `--no-codesign`** —— 出的是 unsigned 的 `.app`。**所以 CI 永远撞不上本地的 codesign / iCloud 那些坑** | `.github/workflows/release.yml` 的 `ios` job | 注释写明了「签名/上架要走正式的证书与 provisioning profile，在 fork 自己的 workflow 里配」 |
| **Android 发布签名需要 4 个 secret**：`KEYSTORE_BASE64` / `KEYSTORE_PASSWORD` / `KEY_ALIAS` / `KEY_PASSWORD`。没配就**当场失败**，不会等编完 4 分钟才报错 | `.github/workflows/release.yml` 的 `android` job | 本地 `flutter build apk --release` 没有 `key.properties` 就退回 debug 签名，照样编得过 |
| **checkout 的 submodule 写法在两个 workflow 里不一样**：`ci.yml` 的 verify job 是 `submodules: true`，`release.yml` 是 `submodules: recursive`。`CONTRIBUTING.md` 写的是「CI 的 checkout 已带 `submodules: recursive`」—— **跟 `ci.yml` 实际写法不一致**。`base-guard.yml` 则是**刻意不拉**子模块（它只比对 gitlink 指针） | `.github/workflows/*.yml` | 各 workflow 各写各的，容易漏看 |
| **只有 verify job 拉子模块** —— analyze / test / build / backend 四个 job 的 checkout 都没写 `submodules`。因为只有 `verify` 里有 `scripts/checks/submodules.sh` 这道门禁 | `.github/workflows/ci.yml` | 门禁跟 checkout 参数分散在两个地方 |
| **缓存**：Flutter SDK 缓存（`cache: true`）+ npm 缓存（`cache-dependency-path: backend/package-lock.json`） | `.github/workflows/ci.yml` | 本地没这层 |
| **并发取消**：同分支的新 push 会取消正在跑的旧 CI（`concurrency: cancel-in-progress: true`）；release 则是 `false`（发版不能被打断） | `.github/workflows/ci.yml` / `release.yml` | — |
| **Dependabot 每周自动开 PR**：4 个生态 —— pub（根 `pubspec.lock`）、GitHub Actions、`backend/` 的 npm、以及 submodule 指针 | `.github/dependabot.yml` | submodule 那个 PR 不会被 base-guard 拦（指针在 `scripts/check-base-unchanged.sh` 里单独豁免了），但 `.gitmodules` 本身是底座，改了会被拦 |
| **CI 上 verify / contract 单独成 job** | `.github/workflows/ci.yml` 的注释 | 注释写明了理由：这两道不依赖 Flutter SDK，单独一个 job，契约或分层出问题时不用等三分钟的 SDK 安装 |

### 一句话总结

**门禁逻辑只有一份，在 `scripts/ci.sh`；workflow 只决定「在什么环境跑哪道门禁」。**
所以本地红了 CI 也会红，CI 绿了本地大概率也绿 —— 差别只在环境（SDK 装没装、子模块拉没拉、有没有 JDK/Node/Python）和 CI 额外跑的那几样。

---

## 相关文档

| 想知道 | 看哪 |
|---|---|
| 加 app / 加小程序端 / 加自己的门禁 | [`../CONTRIBUTING.md`](../CONTRIBUTING.md) |
| 子模块怎么用（挪指针、别在里面改文件） | [`../rules/SUBMODULES.md`](../rules/SUBMODULES.md) |
| 跨端契约怎么对齐 | [`../rules/MULTI-CLIENT.md`](../rules/MULTI-CLIENT.md) |
| 门禁清单总览 | [`../README.md`](../README.md)「门禁」 |
| 发版流程 | [`RELEASING.md`](RELEASING.md) |
