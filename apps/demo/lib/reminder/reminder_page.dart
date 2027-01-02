import 'dart:async';

import 'package:kit/kit.dart' show ReminderSchedule;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../notifications/notification_permission_card.dart';
import '../platform/notification_permission.dart';

/// 每日提醒设置页（demo 示范 ReminderSchedule + 撤销 Toast + 通知权限的用法）。
///
/// 时间点规则在 kit 的 [ReminderSchedule]，系统定时在 [ReminderService]；
/// 本页只管展示与交互，删掉一个时间点后给一条「撤销」提示。
/// 权限在用户主动开启开关 / 添加时间时请求，不在页面打开时弹框。
class ReminderPage extends StatefulWidget {
  const ReminderPage({
    super.key,
    required this.schedule,
    required this.onChanged,
    this.permission,
  });

  final ReminderSchedule schedule;
  final VoidCallback onChanged;

  /// 通知权限控制器；给了就在页内显示权限状态与去系统设置入口。
  final NotificationPermissionController? permission;

  @override
  State<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends State<ReminderPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final permission = widget.permission;
    if (permission != null) unawaited(permission.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final permission = widget.permission;
    if (permission == null) return;
    final before = permission.status;
    unawaited(
      permission.refresh().then((_) {
        if (!mounted) return;
        if (before != permission.status && permission.isGranted) {
          widget.onChanged();
        }
        setState(() {});
      }),
    );
  }

  Future<void> _askPermissionIfNeeded() async {
    final permission = widget.permission;
    if (permission == null) return;
    if (permission.isGranted) return;
    await permission.request();
    if (mounted) {
      setState(() {});
      if (permission.isGranted) widget.onChanged();
    }
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      // ui:allow-raw: 系统时间选择器，kit 未封装系统 picker
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    if (widget.schedule.addTime(picked.hour, picked.minute)) {
      widget.onChanged();
      setState(() {});
      unawaited(_askPermissionIfNeeded());
    } else {
      showActionToast(context, message: '这个提醒时间已经加过了');
    }
  }

  void _removeTime(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    if (!widget.schedule.removeTime(hour, minute)) return;
    widget.onChanged();
    setState(() {});
    showUndoableActionToast(
      context,
      '已移除 ${_format(hour, minute)} 的提醒',
      onUndo: () {
        widget.schedule.restoreTime(hour, minute);
        widget.onChanged();
        setState(() {});
      },
    );
  }

  static String _format(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final permission = widget.permission;
    return Scaffold(
      body: KitHeaderScaffold(
        header: const KitHeader(title: '每日提醒'),
        bodyBuilder: (context) => ListView(
          padding: themedInsets(
            context,
            EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 16,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
          ),
          children: [
            if (permission != null) ...[
              NotificationPermissionCard(
                permission: permission,
                onGranted: widget.onChanged,
              ),
              SizedBox(height: themedSpace(context, 16)),
            ],
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: SettingsCard(
                children: [
                  ToggleRow(
                    icon: Icons.alarm_outlined,
                    title: '每日提醒',
                    subtitle: '到点提醒查看今天的待办',
                    isChecked: widget.schedule.enabled,
                    onCheckedChange: (v) {
                      widget.schedule.enabled = v;
                      widget.onChanged();
                      setState(() {});
                      if (v) unawaited(_askPermissionIfNeeded());
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: themedSpace(context, 16)),
            Padding(
              padding: themedInsets(
                context,
                EdgeInsets.symmetric(horizontal: 16),
              ),
              child: SettingsSectionHeader(title: '提醒时间'),
            ),
            SizedBox(height: themedSpace(context, 8)),
            if (widget.schedule.minutesOfDay.isEmpty)
              Padding(
                padding: themedInsets(
                  context,
                  const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: const SettingsCard(
                  children: [EmptyHintRow(text: '还没有设置提醒时间')],
                ),
              )
            else
              Padding(
                padding: themedInsets(
                  context,
                  const EdgeInsets.symmetric(horizontal: 16),
                ),
                child: SettingsCard(
                  children: [
                    for (final m in widget.schedule.minutesOfDay)
                      ListTile(
                        // ui:allow-raw: 提醒时间行需 leading 图标 + trailing 删除按钮，AppListItem 无 leading IconData 槽位
                        leading: Icon(
                          themedIcon(context, Icons.schedule_outlined),
                        ),
                        title: Text(_format(m ~/ 60, m % 60)),
                        trailing: IconButton(
                          icon: Icon(themedIcon(context, Icons.delete_outline)),
                          tooltip: '移除',
                          onPressed: () => _removeTime(m),
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(height: themedSpace(context, 16)),
            Center(
              child: PrimaryButton(text: '添加提醒时间', onPressed: _addTime),
            ),
          ],
        ),
      ),
    );
  }
}
