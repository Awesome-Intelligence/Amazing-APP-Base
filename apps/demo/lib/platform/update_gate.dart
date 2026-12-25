import 'package:http/http.dart' as http;
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_state_store_factory.dart';

/// 更新相关构建期配置（`--dart-define`）—— dev tools 页也读这里，口径只有一处。
///
/// - `UPDATE_MANIFEST_URL` / `UPDATE_GITHUB_REPO`：两者都空 = 完全不检查更新
/// - `UPDATE_MIN_SUPPORTED_VERSION`：客户端最低支持版本门槛，空 = 默认关闭
///   （不额外强制）；远端清单里的 `minSupportedVersion` 仍按现有机制生效
class UpdateBuildConfig {
  const UpdateBuildConfig();

  String get manifestUrl => const String.fromEnvironment('UPDATE_MANIFEST_URL');
  String get githubRepo => const String.fromEnvironment('UPDATE_GITHUB_REPO');

  String get minSupportedVersion =>
      const String.fromEnvironment('UPDATE_MIN_SUPPORTED_VERSION');

  bool get autoCheckEnabled => manifestUrl.isNotEmpty || githubRepo.isNotEmpty;

  bool get mandatoryThresholdConfigured =>
      minSupportedVersion.trim().isNotEmpty;
}

/// 「启动时自动发现新版本」的接线示例（app 层，不是 kit 的一部分）。
///
/// 做的事：
/// 1. 冷启动时调一次 `UpdateChecker.check(currentVersion)` —— 节流在 checker 里
/// 2. 非强制更新：顶部显示可关闭的 [UpdateBanner]，关闭后落盘冷却
///    （`UpdateChecker.dismissBanner` + `UpdateBannerPolicy`）
/// 3. 强制更新（清单 `minSupportedVersion` 或客户端配置门槛命中）：
///    全屏 [UpdateRequiredPage] 挡住，不可关闭；从下载页回来仍继续挡着
///
/// “立即更新”在这里是打开浏览器/应用商店 —— 各端 App 自己换实现
/// （Android 也可以接 in_app_update / Play Core）。
///
/// [checker] 传 null 表示不检查（默认按 `--dart-define` 判断）；
/// 测试传一个假来源就能验证整条交互，不联网。
class UpdateGate extends StatefulWidget {
  const UpdateGate({
    super.key,
    required this.currentVersion,
    required this.child,
    this.checker,
    this.onOpenDownload,
    this.checkOnStart = true,
    this.minSupportedVersion,
  });

  /// 当前版本号（`1.2.0`）。真实项目从 package_info_plus / 构建注入读。
  final String currentVersion;

  final Widget child;

  /// 显式注入的检查器；null 时按 `--dart-define` 自动创建（都没配就不检查）。
  final UpdateChecker? checker;

  /// 打开下载地址。默认走 `url_launcher`，测试里可替换。
  final Future<void> Function(String url)? onOpenDownload;

  /// 关掉自动检查（单测里想单独测 UI 时用）。
  final bool checkOnStart;

  /// 客户端强制更新最低版本门槛（配置注入）。
  ///
  /// null = 读 `--dart-define=UPDATE_MIN_SUPPORTED_VERSION`，空 = 关闭（默认）。
  /// 远端清单里的 `minSupportedVersion` 是另一路信号，两条任一命中都会强制。
  final String? minSupportedVersion;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  http.Client? _client;
  bool _checking = false;
  UpdateChecker? _activeChecker;
  AvailableResult? _available;
  bool _mandatory = false;
  bool _promptVisible = false;

  String? get _configuredFloor {
    final raw = widget.minSupportedVersion ??
        const UpdateBuildConfig().minSupportedVersion;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  void initState() {
    super.initState();
    if (widget.checkOnStart) {
      // 等首帧：提示条/全屏页要用主题，initState 里还没挂上
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking) return;
    _checking = true;
    try {
      final checker = widget.checker ?? await _createChecker();
      if (checker == null || !mounted) return;

      // 失败/节流/已最新都静默：更新检查不该打扰正在用 app 的人
      final result = await checker.check(widget.currentVersion);
      if (!mounted) return;
      if (result is AvailableResult) await _present(checker, result);
    } finally {
      _checking = false;
    }
  }

  Future<void> _present(UpdateChecker checker, AvailableResult available) async {
    final manifest = available.manifest;
    final url = manifest.downloadUrl ?? '';
    final canUpdate = url.isNotEmpty;

    // 清单/配置要求强制更新、却没给下载地址：别把用户卡死在死胡同里，降级成提示条
    final mandatory = _isMandatory(available) && canUpdate;

    if (!mandatory) {
      // 非强制：可关闭提示条；关闭后冷却期内同一版本不再出现
      if (!await checker.shouldShowBanner(manifest.latestVersion)) return;
      if (!mounted) return;
    }
    if (!mounted) return;
    _activeChecker = checker;
    setState(() {
      _available = available;
      _mandatory = mandatory;
      _promptVisible = true;
    });
  }

  bool _isMandatory(AvailableResult available) {
    if (available.mandatory) return true;
    final floorRaw = _configuredFloor;
    if (floorRaw == null) return false;
    final current = AppVersion.parseOrNull(widget.currentVersion);
    final floor = AppVersion.parseOrNull(floorRaw);
    if (current == null || floor == null) return false;
    return current < floor;
  }

  Future<void> _onUpdate() async {
    final url = _available?.manifest.downloadUrl ?? '';
    if (url.isEmpty) return;
    final open = widget.onOpenDownload ?? _launchExternally;
    try {
      await open(url);
    } on Exception {
      // 没有能处理的应用 / 用户取消：静默算了 —— 更新提示不该把 app 弄崩
    }
  }

  Future<void> _dismissBanner() async {
    final available = _available;
    if (available == null) return;
    if (mounted) setState(() => _promptVisible = false);
    try {
      await _activeChecker?.dismissBanner(available.manifest.latestVersion);
    } catch (_) {
      // 落盘失败不影响本次关闭；下次启动可能再提示一次。
    }
  }

  static Future<void> _launchExternally(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// 按构建配置选版本源；两个都没配就返回 null（内测包常见：完全不检查）。
  Future<UpdateChecker?> _createChecker() async {
    const config = UpdateBuildConfig();
    if (!config.autoCheckEnabled) return null;

    final store = await createUpdateStateStore();
    final client = _client ??= http.Client();
    final UpdateSource source = config.manifestUrl.isNotEmpty
        ? HttpUpdateSource(client, config.manifestUrl)
        : GitHubReleaseSource(client, config.githubRepo);
    return UpdateChecker(source: source, stateStore: store);
  }

  @override
  Widget build(BuildContext context) {
    final available = _available;
    Widget content = widget.child;

    if (available != null && _promptVisible) {
      final manifest = available.manifest;
      final canUpdate = (manifest.downloadUrl ?? '').isNotEmpty;
      if (_mandatory) {
        content = Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: UpdateRequiredPage(
                latestVersion: manifest.latestVersion,
                currentVersion: widget.currentVersion,
                releaseNotes: manifest.releaseNotes,
                onUpdate: _onUpdate,
                updateEnabled: canUpdate,
              ),
            ),
          ],
        );
      } else {
        content = Stack(
          children: [
            widget.child,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: UpdateBanner(
                latestVersion: manifest.latestVersion,
                onUpdate: _onUpdate,
                onDismiss: _dismissBanner,
                updateEnabled: canUpdate,
              ),
            ),
          ],
        );
      }
    }

    return PopScope(
      canPop: !(_mandatory && _promptVisible),
      child: content,
    );
  }
}
