import 'package:kit/kit.dart' as kit;
import 'package:kit_membership/membership.dart' as mship;

/// demo 的整套持久化存储 —— 每份数据一个独立后端，互不覆盖。
///
/// 为什么必须分开：
/// - `EntityStore` 的目录（待办 / 通知）按实体分文件，可以共享一个根目录下的不同子目录；
/// - `StorageBackend` 是**单文件整份覆盖**，设置 / 引导 / 会员 / 聊天记录各用各的文件。
///
/// 平台差异由 `app_storage_factory.dart` 的条件导出决定：
/// - 移动端 / 桌面：`FileEntityStore` + `FileStorageBackend`（app 私有目录）
/// - Web：全部退化成内存实现（刷新后丢数据，可接受；要保留就换 localStorage 实现）
class AppStorage {
  const AppStorage({
    required this.todos,
    required this.notifications,
    required this.settings,
    required this.onboarding,
    required this.membership,
    required this.membershipUsage,
    required this.chatHistory,
    required this.aiConsent,
    required this.reminders,
    required this.ratingPrompt,
    this.preRestoreBackup,
  });

  /// 待办实体（子目录 `todos/`）。
  final kit.EntityStore todos;

  /// 站内通知实体（子目录 `notifications/`）。
  final kit.EntityStore notifications;

  /// 设置（单文件）。
  final kit.StorageBackend settings;

  /// 首次引导完成状态（单文件）。
  final kit.StorageBackend onboarding;

  /// 会员状态（单文件）。
  final mship.StorageBackend membership;

  /// 额度使用计数（单文件）。
  final mship.StorageBackend membershipUsage;

  /// 聊天记录（单文件）。
  final kit.StorageBackend chatHistory;

  /// AI 同意记录（单文件，`AIConsentGate` 读写）。
  final kit.StorageBackend aiConsent;

  /// 每日提醒计划（单文件，`ReminderSchedule` 序列化）。
  final kit.StorageBackend reminders;

  /// 评分弹窗触发状态（单文件，`RatingPromptTracker` 读写）。
  final kit.StorageBackend ratingPrompt;

  /// 导入覆盖前的自动备份落盘位（单文件，`pre-restore-backup.json`）。
  /// 恢复备份前 `BackupService` 会自动把当前数据导出写进这里；null = 仅内存快照。
  final kit.StorageBackend? preRestoreBackup;

  /// 内存实现：测试 / Web / 拿不到私有目录时的降级。
  factory AppStorage.memory() => AppStorage(
        todos: kit.MemoryEntityStore(const kit.JsonCodec()),
        notifications: kit.MemoryEntityStore(const kit.JsonCodec()),
        settings: kit.MemoryStorageBackend(),
        onboarding: kit.MemoryStorageBackend(),
        membership: mship.MemoryStorageBackend(),
        membershipUsage: mship.MemoryStorageBackend(),
        chatHistory: kit.MemoryStorageBackend(),
        aiConsent: kit.MemoryStorageBackend(),
        reminders: kit.MemoryStorageBackend(),
        ratingPrompt: kit.MemoryStorageBackend(),
        preRestoreBackup: kit.MemoryStorageBackend(),
      );
}

/// 把 kit 的 [kit.StorageBackend] 适配成 membership 包的同形接口。
///
/// 两个包各自声明了一份 `StorageBackend`（依赖方向不允许 kit-membership 依赖 kit），
/// 方法完全一样，只差类型。适配器只做转发，不复制任何逻辑。
class MembershipStorageAdapter implements mship.StorageBackend {
  const MembershipStorageAdapter(this._inner);

  final kit.StorageBackend _inner;

  @override
  Future<String?> read() => _inner.read();

  @override
  Future<void> write(String? content) => _inner.write(content);
}
