import 'dart:io';

import 'package:kit/kit.dart';
import 'package:kit/kit_io.dart';
import 'package:path_provider/path_provider.dart';

import 'app_storage.dart';

/// 移动端 / 桌面：全部落到 app 私有目录。
///
/// 文件名和目录名固定 —— 老版本写下的 `chat-history.json` 还能被新版本读回来。
Future<AppStorage> createAppStorage() async {
  final Directory dir = await getApplicationSupportDirectory();
  final base = dir.path;
  String path(String name) => '$base${Platform.pathSeparator}$name';

  return AppStorage(
    // EntityStore 自己按 subdir（todos/ / notifications/）分目录，所以共用根目录。
    todos: FileEntityStore(base, const JsonCodec()),
    notifications: FileEntityStore(base, const JsonCodec()),
    settings: FileStorageBackend(path('settings.json')),
    onboarding: FileStorageBackend(path('onboarding.json')),
    membership: MembershipStorageAdapter(
      FileStorageBackend(path('membership.json')),
    ),
    membershipUsage: MembershipStorageAdapter(
      FileStorageBackend(path('membership-usage.json')),
    ),
    chatHistory: FileStorageBackend(path('chat-history.json')),
    aiConsent: FileStorageBackend(path('ai-consent.json')),
    reminders: FileStorageBackend(path('reminders.json')),
    ratingPrompt: FileStorageBackend(path('rating-prompt.json')),
    preRestoreBackup: FileStorageBackend(path('pre-restore-backup.json')),
  );
}
