import 'dart:convert';

import 'package:demo/backup/demo_backup_service.dart';
import 'package:demo/demo_membership.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/platform/backup_file_gateway.dart';
import 'package:demo/platform/reminder_schedule_store.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart' show AiConsentController;
import 'package:kit_membership/membership.dart' as mship;
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import 'fake_notification_gateway.dart';

/// 测试用文件网关：记录导出内容、返回预设的导入文本。
class _FakeBackupGateway implements BackupFileGateway {
  String? importContent;
  String? savedContent;
  String? savedFileName;
  int saveCalls = 0;
  int pickCalls = 0;

  @override
  Future<String?> saveExport({
    required String fileName,
    required String content,
  }) async {
    saveCalls++;
    savedFileName = fileName;
    savedContent = content;
    return fileName;
  }

  @override
  Future<String?> pickImport() async {
    pickCalls++;
    return importContent;
  }
}

DemoStore _storeOf(AppStorage storage) => DemoStore(
  onboarding: StorageBackedOnboardingStore(storage.onboarding),
  notifications: NotificationStore(storage.notifications),
  todos: TodoStore(storage.todos),
  membershipManager: mship.MembershipManager(
    catalog: demoPlanCatalog,
    store: mship.MembershipStore(storage.membership),
    usage: mship.UsageTracker(storage.membershipUsage),
    productCatalog: demoProductCatalog,
    platform: demoStorePlatform,
  ),
  aiConsent: AiConsentController(read: storage.aiConsent.read, write: storage.aiConsent.write),
);

Future<void> _pumpSettings(
  WidgetTester tester, {
  required DemoStore store,
  required AppStorage storage,
  required BackupFileGateway files,
}) async {
  // 设置页把本地 AI / 模型供应商分组放在 AI 分组之后，卡片变多；
  // 加高测试视口让「导出备份」等下行保持懒加载可见，不改断言口径。
  await tester.binding.setSurfaceSize(const Size(430, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await StorageBackedOnboardingStore(storage.onboarding)
      .complete(demoAppVersion);
  // 固定中文：设置页通用文案来自 KitStrings，跟测试环境 locale 走会变英文。
  store.updateSettings(const AppSettings(language: AppLanguage.chinese));
  final gateway = FakeLocalNotificationGateway();
  await tester.pumpWidget(
    DemoApp(
      store: store,
      storage: storage,
      backupFiles: files,
      notificationGateway: gateway,
      timezoneLocation: tz.UTC,
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
}

void main() {
  group('demo 备份服务', () {
    test('导出 → 解析 → 恢复往返：待办 / 通知 / 设置 / 会员 / 提醒都回来', () async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add(
        '开会',
        remindAt: DateTime(2026, 12, 26, 15),
        priority: TodoPriority.high,
        tags: const ['工作'],
      );
      final n = await store.notifications.add(title: '通知', body: '内容');
      await store.notifications.markRead(n.id);
      store.updateSettings(
        const AppSettings(
          language: AppLanguage.english,
          themeStyle: ThemeStyle.swiss,
        ),
      );
      await storage.settings.write(jsonEncode(store.settings.toJson()));
      await store.membership.activate('pro');
      await store.membership.consume('ai');
      await ReminderScheduleStore(storage.reminders)
          .save(ReminderSchedule(minutesOfDay: [540])..enabled = false);

      final backup = createDemoBackupService(store: store, storage: storage);
      final raw = await backup.exportJson();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      expect(json['formatVersion'], currentBackupFormatVersion);
      expect(json['appId'], demoBackupAppId);
      expect(json['exportedAt'], isA<String>());
      expect(
        (json['domains'] as Map).keys,
        containsAll([
          'todos',
          'notifications',
          'settings',
          'membership',
          'membershipUsage',
          'reminders',
          'onboarding',
          'aiConsent',
          'chatHistory',
        ]),
      );

      final nextStorage = AppStorage.memory();
      final nextStore = _storeOf(nextStorage);
      final nextBackup = createDemoBackupService(
        store: nextStore,
        storage: nextStorage,
      );
      final snapshot = await nextBackup.parse(raw);
      expect(snapshot.exportedAt, isNotNull);
      await nextBackup.restore(snapshot);

      final todo = (await nextStore.todos.list()).single;
      expect(todo.title, '开会');
      expect(todo.remindAt, DateTime(2026, 12, 26, 15));
      expect(todo.priority, TodoPriority.high);
      expect(todo.tags, ['工作']);

      final notification = (await nextStore.notifications.list()).single;
      expect(notification.title, '通知');
      expect(notification.body, '内容');
      expect(notification.read, isTrue);

      expect(nextStore.settings.language, AppLanguage.english);
      expect(nextStore.settings.themeStyle, ThemeStyle.swiss);
      expect(await nextStorage.settings.read(), isNotNull);

      expect(nextStore.membership.plan.id, 'pro');
      expect(await nextStore.membership.remaining('ai'), 299);

      final schedule = await ReminderScheduleStore(nextStorage.reminders)
          .load();
      expect(schedule.minutesOfDay, [540]);
      expect(schedule.enabled, isFalse);
    });

    test('版本不兼容拒绝，不写任何数据', () async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add('保留');
      final backup = createDemoBackupService(store: store, storage: storage);
      final json =
          jsonDecode(await backup.exportJson()) as Map<String, dynamic>;
      json['formatVersion'] = 99;

      await expectLater(
        () => backup.restoreJson(jsonEncode(json)),
        throwsA(isA<BackupFormatException>()),
      );
      expect((await store.todos.list()).single.title, '保留');
    });

    test('损坏文件明确报错且不覆盖现有数据', () async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add('保留');
      final backup = createDemoBackupService(store: store, storage: storage);
      final json =
          jsonDecode(await backup.exportJson()) as Map<String, dynamic>;
      (json['domains'] as Map<String, dynamic>)['todos'] = 'broken';

      await expectLater(
        () => backup.restoreJson(jsonEncode(json)),
        throwsA(isA<BackupFormatException>()),
      );
      expect((await store.todos.list()).single.title, '保留');

      await expectLater(
        () => backup.restoreJson('{坏数据'),
        throwsA(isA<BackupFormatException>()),
      );
      expect((await store.todos.list()).single.title, '保留');
    });
  });

  group('权益真锁定', () {
    testWidgets('免费档点导出：弹现有升级面板，不执行操作；主题风格不锁', (tester) async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      final files = _FakeBackupGateway();
      await _pumpSettings(tester, store: store, storage: storage, files: files);

      await tester.tap(find.text('导出备份'));
      await tester.pumpAndSettle();
      expect(find.byType(UpgradeSheet), findsOneWidget);
      expect(files.saveCalls, 0);

      // 关掉面板再点主题风格：不该再弹升级面板，三套风格直接可选。
      Navigator.of(
        tester.element(find.byType(UpgradeSheet)),
        rootNavigator: true,
      ).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('主题风格'));
      await tester.pumpAndSettle();
      expect(find.byType(UpgradeSheet), findsNothing);
      // 设置行的小标题也是当前风格名（默认瑞士），所以限定在选择框里找。
      expect(
        find.descendant(
          of: find.byType(SelectDialog),
          matching: find.text('瑞士'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('高级版：可导出，主题风格同样放行', (tester) async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.membership.activate('premium');
      final files = _FakeBackupGateway();
      await _pumpSettings(tester, store: store, storage: storage, files: files);

      await tester.tap(find.text('导出备份'));
      await tester.pumpAndSettle();
      expect(find.byType(UpgradeSheet), findsNothing);
      expect(files.saveCalls, 1);
      expect(files.savedContent, contains('"formatVersion": 1'));
      expect(files.savedContent, contains(demoBackupAppId));
      expect(find.textContaining('已导出备份'), findsOneWidget);

      await tester.tap(find.text('主题风格'));
      await tester.pumpAndSettle();
      expect(find.byType(UpgradeSheet), findsNothing);
      // 设置行的小标题也是当前风格名（默认瑞士），所以限定在选择框里找。
      expect(
        find.descendant(
          of: find.byType(SelectDialog),
          matching: find.text('瑞士'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('专业版：导出与主题切换都放行', (tester) async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.membership.activate('pro');
      final files = _FakeBackupGateway();
      await _pumpSettings(tester, store: store, storage: storage, files: files);

      await tester.tap(find.text('导出备份'));
      await tester.pumpAndSettle();
      expect(files.saveCalls, 1);
      expect(find.byType(UpgradeSheet), findsNothing);

      await tester.tap(find.text('主题风格'));
      await tester.pumpAndSettle();
      expect(find.byType(UpgradeSheet), findsNothing);
      // 设置行的小标题也是当前风格名（默认瑞士），所以限定在选择框里找。
      expect(
        find.descendant(
          of: find.byType(SelectDialog),
          matching: find.text('瑞士'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('导入不锁权益：免费档也能选文件、校验后确认覆盖', (tester) async {
      // 准备一份带一条待办的备份。
      final sourceStorage = AppStorage.memory();
      final sourceStore = _storeOf(sourceStorage);
      await sourceStore.todos.add('新待办');
      final raw = await createDemoBackupService(
        store: sourceStore,
        storage: sourceStorage,
      ).exportJson();

      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add('旧待办');
      final files = _FakeBackupGateway()..importContent = raw;
      await _pumpSettings(tester, store: store, storage: storage, files: files);

      await tester.ensureVisible(find.text('导入备份'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入备份'));
      await tester.pumpAndSettle();
      expect(files.pickCalls, 1);
      expect(find.byType(UpgradeSheet), findsNothing);
      expect(find.text('覆盖导入'), findsOneWidget);
      // 确认前不覆盖。
      expect((await store.todos.list()).single.title, '旧待办');

      await tester.tap(find.text('覆盖导入'));
      await tester.pumpAndSettle();
      expect((await store.todos.list()).single.title, '新待办');
      expect(find.textContaining('导入完成'), findsOneWidget);
    });

    testWidgets('坏文件：明确报错，不弹确认、不覆盖现有数据', (tester) async {
      final storage = AppStorage.memory();
      final store = _storeOf(storage);
      await store.todos.add('保留');
      final files = _FakeBackupGateway()..importContent = '{坏数据';
      await _pumpSettings(tester, store: store, storage: storage, files: files);

      await tester.ensureVisible(find.text('导入备份'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入备份'));
      await tester.pumpAndSettle();
      expect(find.textContaining('导入失败'), findsOneWidget);
      expect(find.text('覆盖导入'), findsNothing);
      expect((await store.todos.list()).single.title, '保留');
    });
  });
}
