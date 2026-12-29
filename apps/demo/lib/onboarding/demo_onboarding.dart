import 'package:kit/kit.dart' show AppLanguage;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// demo 的欢迎页内容 —— 仿 iOS 提醒事项首次打开那张：
/// 一句大标题 + 四条「图标组 / 粗体标题 / 灰色说明」+ 底部「继续」。
///
/// 图标和颜色属于**内容**，由 app 给；底座只管排版、弹起和写盘。
/// 业务 app 照这个文件改文字/图标/颜色/条数即可。
///
/// 文案只写 demo **真有的**能力：聊天一句话建待办、删除可撤销、每日提醒、
/// 聊天记录重启保留。别写没接的功能（自动归类 / 共享 / 标签 / 网页链接捕获）。
class DemoOnboardingContent {
  const DemoOnboardingContent({required this.title, required this.items});

  final String title;
  final List<FeatureIntroItem> items;
}

/// 按当前界面语言取欢迎页内容。
DemoOnboardingContent demoOnboardingFor(BuildContext context) =>
    demoOnboardingForLanguage(currentLanguageOf(context));

/// 四种界面语言的文案表。app 自己的文案不进 `KitStrings`（底座不写业务词汇）。
DemoOnboardingContent demoOnboardingForLanguage(AppLanguage language) {
  return switch (language) {
    AppLanguage.traditionalChinese => const DemoOnboardingContent(
        title: '歡迎使用待辦助手',
        items: [
          FeatureIntroItem(
            icons: [Icons.chat_bubble_outline_rounded, Icons.checklist_rounded],
            title: '聊天一句話建待辦',
            description: '在待辦頁輸入框說一句話，助手會呼叫工具記成待辦；也可以手動新增。',
            tintColor: Color(0xFF34C759),
          ),
          FeatureIntroItem(
            icons: [Icons.undo_rounded],
            title: '刪除可復原',
            description: '刪除待辦後會出現「復原」提示，點一下就能恢復。',
            tintColor: Color(0xFFFF9500),
          ),
          FeatureIntroItem(
            icons: [Icons.alarm_rounded, Icons.schedule_rounded],
            title: '每日提醒',
            description: '在設定裡新增每天的提醒時間，到點提醒你查看待辦。',
            tintColor: Color(0xFF007AFF),
          ),
          FeatureIntroItem(
            icons: [Icons.history_rounded, Icons.chat_rounded],
            title: '聊天記錄重啟保留',
            description: '對話記錄會保存在本機，重啟應用後仍可繼續查看。',
            tintColor: Color(0xFF5856D6),
          ),
        ],
      ),
    AppLanguage.english => const DemoOnboardingContent(
        title: 'Welcome to Todo Assistant',
        items: [
          FeatureIntroItem(
            icons: [Icons.chat_bubble_outline_rounded, Icons.checklist_rounded],
            title: 'Add todos by chatting',
            description:
                'Type a sentence in the Todo tab and the assistant calls a tool to add it — or add one manually.',
            tintColor: Color(0xFF34C759),
          ),
          FeatureIntroItem(
            icons: [Icons.undo_rounded],
            title: 'Undo deletions',
            description:
                'Deleting a todo shows an Undo prompt; tap it to bring the todo back.',
            tintColor: Color(0xFFFF9500),
          ),
          FeatureIntroItem(
            icons: [Icons.alarm_rounded, Icons.schedule_rounded],
            title: 'Daily reminders',
            description:
                'Set daily reminder times in Settings to get a nudge to check your todos.',
            tintColor: Color(0xFF007AFF),
          ),
          FeatureIntroItem(
            icons: [Icons.history_rounded, Icons.chat_rounded],
            title: 'Chat history survives restarts',
            description:
                'Your conversation is saved on this device and is still there after you reopen the app.',
            tintColor: Color(0xFF5856D6),
          ),
        ],
      ),
    AppLanguage.japanese => const DemoOnboardingContent(
        title: 'ToDoアシスタントへようこそ',
        items: [
          FeatureIntroItem(
            icons: [Icons.chat_bubble_outline_rounded, Icons.checklist_rounded],
            title: 'チャットでToDoを作成',
            description: '入力欄に一言送ると、アシスタントがツールを呼び出してToDoに記録します。手動で追加することもできます。',
            tintColor: Color(0xFF34C759),
          ),
          FeatureIntroItem(
            icons: [Icons.undo_rounded],
            title: '削除は元に戻せる',
            description: 'ToDoを削除すると「元に戻す」のヒントが表示され、タップすると復元できます。',
            tintColor: Color(0xFFFF9500),
          ),
          FeatureIntroItem(
            icons: [Icons.alarm_rounded, Icons.schedule_rounded],
            title: '毎日のリマインダー',
            description: '設定で毎日のリマインダー時刻を追加すると、時間になったらToDoを確認するよう通知します。',
            tintColor: Color(0xFF007AFF),
          ),
          FeatureIntroItem(
            icons: [Icons.history_rounded, Icons.chat_rounded],
            title: 'チャット履歴は再起動後も残る',
            description: '会話履歴はこの端末に保存され、アプリを再起動しても続きから確認できます。',
            tintColor: Color(0xFF5856D6),
          ),
        ],
      ),
    _ => const DemoOnboardingContent(
        title: '欢迎使用待办助手',
        items: [
          FeatureIntroItem(
            icons: [Icons.chat_bubble_outline_rounded, Icons.checklist_rounded],
            title: '聊天一句话建待办',
            description: '在待办页输入框说一句话，助手会调用工具记成待办；也可以手动添加。',
            tintColor: Color(0xFF34C759),
          ),
          FeatureIntroItem(
            icons: [Icons.undo_rounded],
            title: '删除可撤销',
            description: '删除待办后会弹出「撤销」提示，点一下就能恢复。',
            tintColor: Color(0xFFFF9500),
          ),
          FeatureIntroItem(
            icons: [Icons.alarm_rounded, Icons.schedule_rounded],
            title: '每日提醒',
            description: '在设置里添加每天的提醒时间，到点提醒你查看待办。',
            tintColor: Color(0xFF007AFF),
          ),
          FeatureIntroItem(
            icons: [Icons.history_rounded, Icons.chat_rounded],
            title: '聊天记录重启保留',
            description: '对话记录保存在本机，重启应用后还能接着看。',
            tintColor: Color(0xFF5856D6),
          ),
        ],
      ),
  };
}

/// App 图标，仿 iOS「密码」App 那张：黑圆角方块 + 三把彩色钥匙。
/// 真 app 换成自己的启动图即可（传任意 Widget）；不想要就别传。
///
/// [size] 给不同场景缩放用（欢迎页 84、设置页品牌页脚 56）。
Widget demoAppLogo({double size = 84}) => SizedBox.square(
  dimension: size,
  child: FittedBox(
    fit: BoxFit.contain,
    child: Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        // ui:allow-raw: 欢迎页 App 图标插画（模拟近黑图标底 + 三把钥匙），非界面表面
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Positioned(left: 18, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFFFFD60A))),
          Positioned(left: 28, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFF30D158))),
          Positioned(left: 38, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFF0A84FF))),
        ],
      ),
    ),
  ),
);

/// 欢迎页标题上方的 App 图标。
final Widget demoFeatureAppIcon = Center(child: demoAppLogo());
