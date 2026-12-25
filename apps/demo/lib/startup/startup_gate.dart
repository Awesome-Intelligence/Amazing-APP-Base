import 'dart:async';

import 'package:kit/kit.dart'
    show AppSettings, ReminderSchedule, classifyStartupFailure;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../platform/app_storage.dart';
import '../platform/app_storage_factory.dart';
import '../platform/reminder_schedule_store.dart';

/// 启动初始化产出的依赖。
class DemoBootstrap {
  const DemoBootstrap({required this.storage, this.reminderSchedule});

  final AppStorage storage;
  final ReminderSchedule? reminderSchedule;
}

/// 真实启动初始化：拿私有存储 + 预读提醒计划。
///
/// 失败不再静默退化成内存（那样用户会以为数据全丢了）—— 抛给
/// [DemoStartupGate] 展示错误屏，用户点重试会重新跑一遍。
Future<DemoBootstrap> initDemoBootstrap() async {
  final storage = await createAppStorage();
  final schedule = await ReminderScheduleStore(storage.reminders).load();
  return DemoBootstrap(storage: storage, reminderSchedule: schedule);
}

/// 启动闸门：初始化中 → 成功进 [DemoApp]；失败显示 [StartupErrorScreen]。
///
/// [initialize] 可注入，单测用它模拟「第一次失败、重试成功」，不碰真实平台目录。
class DemoStartupGate extends StatefulWidget {
  const DemoStartupGate({
    super.key,
    this.initialize,
    this.settings = const AppSettings(),
  });

  final Future<DemoBootstrap> Function()? initialize;

  /// 启动错误屏 / 加载态用的设置（测试固定中文）。
  final AppSettings settings;

  @override
  State<DemoStartupGate> createState() => _DemoStartupGateState();
}

class _DemoStartupGateState extends State<DemoStartupGate> {
  DemoBootstrap? _bootstrap;
  Object? _error;
  bool _initializing = true;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final attempt = ++_attempt;
    if (mounted) {
      setState(() {
        _initializing = true;
        _error = null;
      });
    }
    try {
      final result = await (widget.initialize ?? initDemoBootstrap)();
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _bootstrap = result;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _error = e;
        _initializing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bootstrap = _bootstrap;
    if (bootstrap != null) {
      return DemoApp(
        storage: bootstrap.storage,
        reminderSchedule: bootstrap.reminderSchedule,
      );
    }

    final error = _error;
    return KitAppShell(
      settings: widget.settings,
      home: error == null
          ? const Scaffold(body: Center(child: CenteredLoading()))
          : StartupErrorScreen(
              kind: classifyStartupFailure(error),
              onRetry: () => unawaited(_run()),
              retrying: _initializing,
              detail: error.toString(),
            ),
    );
  }
}
