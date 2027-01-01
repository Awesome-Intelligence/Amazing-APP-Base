import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';
import 'text_fields.dart';

/// 聊天输入栏 —— 玻璃浮层输入胶囊 + 发送状态按钮 + 语音入口。
///
/// 结构：`[ComposerField（iOS 26 液态玻璃胶囊 + 语音键）] [发送圆钮] [忙碌小转圈]`，
/// 底部交给 `SafeArea` 避开 Home 指示条，整体随键盘上推（Scaffold 默认
/// `resizeToAvoidBottomInset` 时不用传 [liftForKeyboard]；自绘全屏/浮层宿主
/// 传 true 让本组件自己加 `viewInsets.bottom`）。
///
/// 发送按钮随输入状态变化：
/// - 有非空文本且不忙碌 → 强调色实心圆（可点）；
/// - 空文本 / 禁用 / 忙碌 → 禁用灰（不可点，读屏标 disabled）；
/// - 忙碌时右侧显示 16pt 小转圈（不撑高输入栏）。
class ChatComposerBar extends StatelessWidget {
  const ChatComposerBar({
    super.key,
    required this.controller,
    required this.placeholder,
    required this.onSend,
    required this.onMicTap,
    required this.micContentDescription,
    this.onValueChange,
    this.focusNode,
    this.busy = false,
    this.enabled = true,
    this.showVoiceEntry = true,
    this.liftForKeyboard = false,
    this.sendKey,
    this.busyLabel,
  });

  final TextEditingController controller;
  final String placeholder;
  final VoidCallback onSend;
  final VoidCallback onMicTap;

  /// 语音键的无障碍描述（必需）。
  final String micContentDescription;

  final ValueChanged<String>? onValueChange;
  final FocusNode? focusNode;
  final bool busy;
  final bool enabled;

  /// 是否显示语音入口（没有语音能力时传 false 隐藏）。
  final bool showVoiceEntry;

  /// 由本组件自己叠加键盘高度（Scaffold 已 resize 时保持 false，避免双倍上推）。
  final bool liftForKeyboard;
  final Key? sendKey;

  /// 忙碌态读屏描述（默认取「正在思考…」）。
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final canType = enabled && !busy;
    final bar = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: ComposerField(
                value: controller.text,
                controller: controller,
                onValueChange: onValueChange ?? (_) {},
                placeholder: placeholder,
                onMicTap: showVoiceEntry ? onMicTap : () {},
                micContentDescription: micContentDescription,
                onSubmit: canType ? onSend : null,
                focusNode: focusNode,
                inlineSend: false,
                enabled: canType,
                showMic: showVoiceEntry,
              ),
            ),
            SizedBox(width: themedSpace(context, 8)),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final canSend = canType && value.text.trim().isNotEmpty;
                return FilledIconButton(
                  key: sendKey,
                  icon: Icons.arrow_upward,
                  tooltip: strings.send,
                  enabled: canSend,
                  onPressed: canSend ? onSend : null,
                );
              },
            ),
            if (busy) ...[
              SizedBox(width: themedSpace(context, 8)),
              Semantics(
                label: busyLabel ?? strings.chatThinking,
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: tokens.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (!liftForKeyboard) return bar;
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    // 键盘高度由系统逐帧推进（`viewInsets` 已带键盘动画曲线），这里直接垫开
    // 即可；再套一层 AnimatedPadding 会和系统键盘动画叠加，输入栏先冲过头再
    // 回落（「点输入时界面跳一下」的根因）。
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: bar,
    );
  }
}
