// Temporary screenshot entrypoint — not part of the app, removed before commit.
import 'package:material_ui/material_ui.dart';

import 'main.dart';
import 'platform/app_storage_factory.dart';
import 'platform/reminder_schedule_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await createAppStorage();
  final schedule = await ReminderScheduleStore(storage.reminders).load();
  runApp(
    DemoApp(
      storage: storage,
      reminderSchedule: schedule,
      initialLocation: const String.fromEnvironment(
        'SHOT_ROUTE',
        defaultValue: '/showcase',
      ),
    ),
  );
}
