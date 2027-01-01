import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_agent/kit_agent.dart'
    show
        LocalModelDeviceUnsupported,
        LocalModelDownloading,
        LocalModelError,
        LocalModelNotDownloaded,
        LocalModelReady,
        LocalModelState,
        LocalModelThermalThrottled,
        LocalRoutingPolicy;
import 'package:kit_membership/membership.dart'
    show BillingProvider, Membership;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../backup/demo_backup_service.dart';
import '../demo_store.dart';
import '../dev/dev_tools_guard.dart';
import '../i18n/demo_strings.dart';
import '../local_ai/local_ai_demo_controller.dart';
import '../membership/upgrade_flow.dart';
import '../onboarding/demo_onboarding.dart';
import '../platform/app_review_service.dart';
import '../platform/app_storage.dart';
import '../platform/backup_file_gateway.dart';
import '../platform/share_service.dart';

/// demo 的设置页：底座通用设置 + 数据备份 + 帮助。
///
/// 权益锁定只落在导出上：
/// - 导出查 `membership.has('export')`，拦住时直接弹现有 `UpgradeSheet`（不新造付费墙）；
/// - 导入**不锁**：用户拿回自己的备份不该收费；
/// - 主题风格**不锁**：五套风格谁都能切。底座仍留着 `SettingsScreen.canChangeThemeStyle`
///   闸门，别的 app 想拿它接权益随时能接 —— demo 只是不再用它挡主题。
class DemoSettingsPage extends StatefulWidget {
  const DemoSettingsPage({
    super.key,
    required this.store,
    required this.storage,
    required this.billing,
    required this.files,
    required this.appVersion,
    required this.onBackClick,
    this.onBackupRestored,
    this.shareService,
    this.onOpenStoreReview,
    this.onOpenWebsite,
    this.isDebugBuild,
  });

  final DemoStore store;
  final AppStorage storage;
  final BillingProvider billing;
  final BackupFileGateway files;
  final String appVersion;
  final VoidCallback onBackClick;
  final Future<void> Function()? onBackupRestored;

  /// 分享实现；null 时走 share_plus（测试可注入假实现）。
  final ShareService? shareService;

  /// 「去商店评价」手动入口；null 时走商店写评价页（返回是否成功打开）。
  /// 手动入口不走系统评分 API，避免配额用完后按钮点了没反应。
  final Future<bool> Function()? onOpenStoreReview;

  /// 打开品牌官网；null 时走 url_launcher（测试可注入假实现）。
  final Future<void> Function(String url)? onOpenWebsite;

  /// 覆盖构建模式判断（null = `kDebugMode`）；单测模拟 release 时传 false。
  final bool? isDebugBuild;

  @override
  State<DemoSettingsPage> createState() => _DemoSettingsPageState();
}

class _DemoSettingsPageState extends State<DemoSettingsPage> {
  late final BackupService _backup = createDemoBackupService(
    store: widget.store,
    storage: widget.storage,
    // 恢复前自动备份当前数据到 pre-restore-backup.json（写盘失败则中止恢复）。
    autoBackupSaver: (backupJson) async {
      await widget.storage.preRestoreBackup?.write(backupJson);
    },
  );
  late final StreamSubscription<Membership> _membershipSub;
  late final ShareService _share =
      widget.shareService ?? const PlatformShareService();

  DemoStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_onChanged);
    store.aiConsent.addListener(_onChanged);
    store.localAi.addListener(_onChanged);
    store.aiProviders.addListener(_onChanged);
    _membershipSub = store.membership.membership.listen((_) => _onChanged());
  }

  @override
  void dispose() {
    store.removeListener(_onChanged);
    store.aiConsent.removeListener(_onChanged);
    store.localAi.removeListener(_onChanged);
    store.aiProviders.removeListener(_onChanged);
    unawaited(_membershipSub.cancel());
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _toast(String text) {
    ui.showAppNotice(context, message: text);
  }

  Future<void> _openUpgrade() async {
    await showDemoUpgradePanel(
      context,
      membership: store.membership,
      billing: widget.billing,
      onNotice: _toast,
      onResult: _toast,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _export() async {
    // 导出权益：免费档点导出直接弹现有升级面板。
    if (!store.membership.has('export')) {
      await _openUpgrade();
      return;
    }
    try {
      final json = await _backup.exportJson();
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final fileName =
          'todo-backup-${now.year}${two(now.month)}${two(now.day)}'
          '-${two(now.hour)}${two(now.minute)}${two(now.second)}.json';
      final location = await widget.files.saveExport(
        fileName: fileName,
        content: json,
      );
      if (!mounted || location == null) return;
      _toast('已导出备份：$location');
    } catch (e) {
      if (mounted) _toast('导出失败：$e');
    }
  }

  Future<void> _import() async {
    // 导入不查会员权益：备份是用户自己的数据，拿回来不该收费。
    String? raw;
    try {
      raw = await widget.files.pickImport();
    } catch (e) {
      if (mounted) _toast('读取文件失败：$e');
      return;
    }
    if (raw == null || !mounted) return;

    // 先完整校验（版本 / appId / 各数据域）—— 坏文件在这里报错，现有数据不动。
    final BackupSnapshot snapshot;
    try {
      snapshot = await _backup.parse(raw);
    } on BackupFormatException catch (e) {
      if (mounted) _toast('导入失败：${e.message}');
      return;
    } catch (_) {
      if (mounted) _toast('导入失败：备份文件已损坏');
      return;
    }
    if (!mounted) return;

    final ok = await ui.ConfirmDialog.show(
      context,
      title: '导入备份',
      message: '将用备份覆盖当前的待办、通知、设置与会员状态，确定继续吗？',
      confirmText: '覆盖导入',
    );
    if (!ok || !mounted) return;

    try {
      await _backup.restore(snapshot);
      await store.reloadNotifications();
      await widget.onBackupRestored?.call();
      if (mounted) _toast('导入完成');
    } catch (e) {
      if (mounted) _toast('导入失败：$e');
    }
  }

  void _replayOnboarding() {
    final onboarding = demoOnboardingFor(context);
    ui.FeatureIntroSheet.show(
      context,
      title: onboarding.title,
      items: onboarding.items,
      appIcon: demoFeatureAppIcon,
    );
  }

  Future<void> _shareApp() async {
    final strings = ui.KitStringsScope.of(context);
    try {
      await _share.shareText(
        strings.shareAppMessage('待办助手', demoShareLink),
        subject: strings.shareAppTitle,
      );
    } catch (e) {
      if (mounted) _toast('${strings.operationFailed}：$e');
    }
  }

  Future<void> _openStoreReview() async {
    final opener = widget.onOpenStoreReview ?? openDemoStoreReviewPage;
    try {
      final ok = await opener();
      if (!ok && mounted) {
        _toast(ui.KitStringsScope.of(context).ratingStoreOpenFailed);
      }
    } catch (_) {
      if (mounted) {
        _toast(ui.KitStringsScope.of(context).ratingStoreOpenFailed);
      }
    }
  }

  Future<void> _openBrandWebsite(String url) async {
    final opener = widget.onOpenWebsite;
    if (opener != null) {
      await opener(url);
      return;
    }
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  String _appName(BuildContext context) =>
      switch (ui.currentLanguageOf(context)) {
        AppLanguage.english => 'Todo Assistant',
        AppLanguage.traditionalChinese => '待辦助手',
        AppLanguage.japanese => 'ToDoアシスタント',
        AppLanguage.system || AppLanguage.chinese => '待办助手',
      };

  LocalAiDemoState _demoStateOf(LocalModelState state) => switch (state) {
    LocalModelNotDownloaded() => LocalAiDemoState.notDownloaded,
    LocalModelDownloading() => LocalAiDemoState.downloading,
    LocalModelReady() => LocalAiDemoState.ready,
    LocalModelDeviceUnsupported() => LocalAiDemoState.unsupported,
    LocalModelThermalThrottled() => LocalAiDemoState.thermal,
    LocalModelError() => LocalAiDemoState.notDownloaded,
  };

  LocalModelState _demoStatePreview(LocalAiDemoState state) => switch (state) {
    LocalAiDemoState.notDownloaded => const LocalModelNotDownloaded(),
    LocalAiDemoState.downloading => const LocalModelDownloading(0.42),
    LocalAiDemoState.ready => const LocalModelReady(),
    LocalAiDemoState.unsupported => const LocalModelDeviceUnsupported(
      'lowMemory',
    ),
    LocalAiDemoState.thermal => const LocalModelThermalThrottled(),
  };

  String _policyLabel(DemoStrings strings, LocalRoutingPolicy policy) =>
      switch (policy) {
        LocalRoutingPolicy.localOnly => strings.localAiPolicyLocalOnly,
        LocalRoutingPolicy.localPreferred =>
          strings.localAiPolicyLocalPreferred,
        LocalRoutingPolicy.cloudOnly => strings.localAiPolicyCloudOnly,
      };

  static const _localAiPolicies = [
    LocalRoutingPolicy.localOnly,
    LocalRoutingPolicy.localPreferred,
    LocalRoutingPolicy.cloudOnly,
  ];

  Future<void> _pickLocalAiDemoState() async {
    final strings = DemoStrings.of(context);
    final kit = ui.KitStringsScope.of(context);
    const states = LocalAiDemoState.values;
    final index = await ui.SelectDialog.show(
      context,
      title: strings.localAiDemoStateRow,
      options: [
        for (final s in states)
          ui.KitStringsLocalAi(kit).localAiStateTitle(_demoStatePreview(s)),
      ],
      selectedIndex: states.indexOf(_demoStateOf(store.localAi.state)),
      immediate: true,
    );
    if (index != null) await store.localAi.setDemoState(states[index]);
  }

  Future<void> _pickLocalAiPolicy() async {
    final strings = DemoStrings.of(context);
    final index = await ui.SelectDialog.show(
      context,
      title: strings.localAiPolicyRow,
      options: [for (final p in _localAiPolicies) _policyLabel(strings, p)],
      selectedIndex: _localAiPolicies.indexOf(store.localAi.policy),
      immediate: true,
    );
    if (index != null) store.localAi.setPolicy(_localAiPolicies[index]);
  }

  /// 少量互斥选项的设置行：iOS 26 点行弹出下拉菜单、点选即生效（不弹模态选择框）；
  /// 其它主题保留原 SelectDialog（点选即生效）流程。
  Widget _pickerRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required List<String> options,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
    required VoidCallback onOpenDialog,
  }) {
    if (ui.KitTheme.of(context).themeStyle != ThemeStyle.ios26) {
      return ui.AppSettingsRow(
        icon: icon,
        title: title,
        value: value,
        onClick: onOpenDialog,
      );
    }
    return ui.SimpleMenuAnchor(
      items: [
        for (var i = 0; i < options.length; i++)
          ui.SimpleMenuItem(title: options[i], selected: i == selectedIndex),
      ],
      onItemSelected: (parentIndex, _) => onSelected(parentIndex),
      builder: (context, toggle) => ui.AppSettingsRow(
        icon: icon,
        title: title,
        value: value,
        onClick: toggle,
      ),
    );
  }

  String _aiProviderSummary(ui.KitStrings strings) {
    final controller = store.aiProviders;
    final model =
        controller.effectiveModelPreset?.displayName ??
        controller.effectiveModelId;
    final provider = strings.aiProviderLabel(controller.preset);
    return model.isEmpty ? provider : '$provider · $model';
  }

  @override
  Widget build(BuildContext context) {
    final canExport = store.membership.has('export');
    final strings = ui.KitStringsScope.of(context);
    final demoStrings = DemoStrings.of(context);
    return ui.SettingsScreen(
      settings: store.settings,
      onSettingsChange: store.updateSettings,
      onBackClick: widget.onBackClick,
      // 页面透明：底色与质感层（毛玻璃 / 纸纹）由 app 外壳统一铺。
      backgroundColor: Colors.transparent,
      extraSections: [
        ui.SettingsSectionHeader(title: strings.aiSettingsSection),
        ui.SettingsCard(
          children: [
            ui.ToggleRow(
              icon: Icons.auto_awesome_outlined,
              title: strings.aiAssistantTitle,
              subtitle: strings.aiAssistantSubtitle,
              isChecked: !store.aiConsent.userDisabled,
              onCheckedChange: (enabled) =>
                  store.aiConsent.setUserDisabled(!enabled),
            ),
            ui.AppSettingsRow(
              icon: Icons.cloud_outlined,
              title: strings.aiProvidersSection,
              value: _aiProviderSummary(strings),
              onClick: () => context.push('/settings/ai-providers'),
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: demoStrings.localAiSectionTitle),
        ui.SettingsCard(
          children: [
            ui.LocalAiToggleRow(
              isChecked: store.localAi.enabled,
              onCheckedChange: store.localAi.setEnabled,
            ),
            ui.LocalAiStatusRow(state: store.localAi.state),
            if (store.localAi.enabled &&
                store.localAi.state is LocalModelNotDownloaded &&
                store.localAi.promptDismissed)
              ui.AppSettingsRow(
                icon: Icons.cloud_download_outlined,
                title: demoStrings.localAiDownloadModelRow,
                onClick: store.localAi.showPrompt,
              ),
            ui.AppSettingsRow(
              icon: Icons.chat_bubble_outline,
              title: demoStrings.localAiOpenChatRow,
              onClick: () => context.push('/local-ai'),
            ),
          ],
        ),
        if (store.localAi.enabled &&
            store.localAi.state is LocalModelNotDownloaded &&
            !store.localAi.promptDismissed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ui.LocalAiDownloadPrompt(
              modelName: store.localAi.provider.spec.displayName,
              modelSizeBytes: store.localAi.provider.spec.sizeBytes,
              onDownload: () => unawaited(store.localAi.download()),
              onLater: store.localAi.dismissPrompt,
            ),
          ),
        if (store.localAi.state case final LocalModelDownloading downloading)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: ui.LocalAiDownloadProgress(
              modelName: store.localAi.provider.spec.displayName,
              progress: downloading.progress,
              onCancel: () => unawaited(store.localAi.cancelDownload()),
            ),
          ),
        ui.SettingsSectionHeader(title: demoStrings.localAiDemoControlsTitle),
        ui.SettingsCard(
          children: [
            _pickerRow(
              context,
              icon: Icons.tune_outlined,
              title: demoStrings.localAiDemoStateRow,
              value: ui.KitStringsLocalAi(ui.KitStringsScope.of(context))
                  .localAiStateTitle(store.localAi.state),
              options: [
                for (final s in LocalAiDemoState.values)
                  ui.KitStringsLocalAi(ui.KitStringsScope.of(context))
                      .localAiStateTitle(_demoStatePreview(s)),
              ],
              selectedIndex: LocalAiDemoState.values.indexOf(
                _demoStateOf(store.localAi.state),
              ),
              onSelected: (i) {
                if (i < 0 || i >= LocalAiDemoState.values.length) return;
                unawaited(
                  store.localAi.setDemoState(LocalAiDemoState.values[i]),
                );
              },
              onOpenDialog: _pickLocalAiDemoState,
            ),
            _pickerRow(
              context,
              icon: Icons.alt_route_outlined,
              title: demoStrings.localAiPolicyRow,
              value: _policyLabel(demoStrings, store.localAi.policy),
              options: [
                for (final p in _localAiPolicies) _policyLabel(demoStrings, p),
              ],
              selectedIndex: _localAiPolicies.indexOf(store.localAi.policy),
              onSelected: (i) {
                if (i < 0 || i >= _localAiPolicies.length) return;
                store.localAi.setPolicy(_localAiPolicies[i]);
              },
              onOpenDialog: _pickLocalAiPolicy,
            ),
            if (store.localAi.state is LocalModelReady ||
                store.localAi.state is LocalModelThermalThrottled)
              ui.AppSettingsRow(
                icon: Icons.delete_outline,
                title: demoStrings.localAiDeleteModelRow,
                onClick: () => unawaited(store.localAi.deleteModel()),
              ),
          ],
        ),
        const ui.SettingsSectionHeader(title: '数据'),
        ui.SettingsCard(
          children: [
            ui.AppSettingsRow(
              icon: Icons.ios_share_outlined,
              title: '导出备份',
              value: canExport ? null : '高级版及以上解锁',
              onClick: _export,
            ),
            ui.AppSettingsRow(
              icon: Icons.file_open_outlined,
              title: '导入备份',
              onClick: _import,
            ),
          ],
        ),
        const ui.SettingsSectionHeader(title: '帮助'),
        ui.SettingsCard(
          children: [
            ui.AppSettingsRow(
              icon: Icons.tour_outlined,
              title: '重新查看引导',
              onClick: _replayOnboarding,
            ),
            ui.AppSettingsRow(
              icon: Icons.alarm_outlined,
              title: '每日提醒',
              onClick: () => context.push('/settings/reminders'),
            ),
            ui.AppSettingsRow(
              icon: Icons.share_outlined,
              title: strings.shareAppTitle,
              onClick: _shareApp,
            ),
            ui.AppSettingsRow(
              icon: Icons.star_outline,
              title: strings.rateAppTitle,
              onClick: _openStoreReview,
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsSection),
        ui.SettingsCard(
          children: [
            ui.AppSettingsRow(
              icon: Icons.tune_outlined,
              title: strings.themeOptionsSection,
              onClick: () => context.push('/settings/theme-options'),
            ),
          ],
        ),
        if (devToolsVisible(isDebug: widget.isDebugBuild)) ...[
          const ui.SettingsSectionHeader(title: '开发者'),
          ui.SettingsCard(
            children: [
              ui.AppSettingsRow(
                icon: Icons.build_outlined,
                title: 'Dev tools',
                onClick: () => context.push('/dev-tools'),
              ),
            ],
          ),
        ],
        if (store.themeOptions.brandFooter) ...[
          ui.SettingsSectionHeader(title: strings.about),
          ui.BrandFooter(
            appName: _appName(context),
            appLogo: demoAppLogo(size: 56),
            version: widget.appVersion,
            onOpenWebsite: _openBrandWebsite,
          ),
        ],
      ],
    );
  }
}
