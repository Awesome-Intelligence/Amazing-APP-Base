import 'package:kit/kit.dart' show ReminderSchedule;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 每日提醒设置页（demo 示范 ReminderSchedule + 撤销 Toast 的用法）。
///
/// 时间点规则在 kit 的 [ReminderSchedule]，系统定时在 [ReminderService]；
/// 本页只管展示与交互，删掉一个时间点后给一条「撤销」提示。
class ReminderPage extends StatefulWidget {
  const ReminderPage({
    super.key,
    required this.schedule,
    required this.onChanged,
  });

  final ReminderSchedule schedule;
  final VoidCallback onChanged;

  @override
  State<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends State<ReminderPage> {
  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    if (widget.schedule.addTime(picked.hour, picked.minute)) {
      widget.onChanged();
      setState(() {});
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
    final tokens = KitTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('每日提醒')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SettingsCard(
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
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSectionHeader(title: '提醒时间'),
          const SizedBox(height: 8),
          if (widget.schedule.minutesOfDay.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  '还没有设置提醒时间',
                  style: tokens.textTheme.bodyMedium?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            SettingsCard(
              children: [
                for (final m in widget.schedule.minutesOfDay)
                  ListTile(
                    leading: const Icon(Icons.schedule_outlined),
                    title: Text(_format(m ~/ 60, m % 60)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: '移除',
                      onPressed: () => _removeTime(m),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          Center(
            child: PrimaryButton(
              text: '添加提醒时间',
              onPressed: _addTime,
            ),
          ),
        ],
      ),
    );
  }
}
