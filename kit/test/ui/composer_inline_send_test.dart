import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// ComposerField 框内发送/停止状态机（iOS 26 输入条）：
/// 空输入隐藏、有文字可发、附件待发送（allowEmptySend）空文字也可发、
/// 流式生成中同一框内位置切停止钮且不再出现发送钮。
void main() {
  Future<void> pumpComposer(
    WidgetTester tester,
    Widget composer,
  ) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        home: Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: composer),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('空输入且无附件：框内发送钮隐藏；有文字后出现恰好一个且位于输入框内、可点', (
    tester,
  ) async {
    var sent = 0;
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpComposer(
      tester,
      ComposerField(
        value: '',
        controller: controller,
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () => sent++,
        showMic: false,
        sendKey: const ValueKey('test-send'),
      ),
    );

    expect(find.byKey(const ValueKey('test-send')), findsNothing);
    expect(find.byTooltip('发送'), findsNothing);

    await tester.enterText(find.byType(TextField), '你好');
    await tester.pump();

    final send = find.byKey(const ValueKey('test-send'));
    expect(send, findsOneWidget);
    expect(
      find.descendant(of: find.byType(ComposerField), matching: send),
      findsOneWidget,
      reason: '发送钮在输入框内',
    );
    expect(find.byTooltip('发送'), findsOneWidget);
    expect(find.byTooltip('停止生成'), findsNothing);
    final rect = tester.getRect(send);
    expect(rect.width, greaterThanOrEqualTo(44));
    expect(rect.height, greaterThanOrEqualTo(44));

    await tester.tap(send);
    await tester.pump();
    expect(sent, 1);
  });

  testWidgets('allowEmptySend（附件待发送）：文字为空也可发送', (tester) async {
    var sent = 0;
    await pumpComposer(
      tester,
      ComposerField(
        value: '',
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () => sent++,
        showMic: false,
        allowEmptySend: true,
        sendKey: const ValueKey('test-send'),
      ),
    );

    final send = find.byKey(const ValueKey('test-send'));
    expect(send, findsOneWidget, reason: '空文字 + allowEmptySend 时发送钮可见');
    expect(
      find.descendant(of: find.byType(ComposerField), matching: send),
      findsOneWidget,
    );
    await tester.tap(send);
    await tester.pump();
    expect(sent, 1);
  });

  testWidgets('busy：同一框内位置切停止钮（发送/停止中心一致），发送钮消失、点击停止', (
    tester,
  ) async {
    var sent = 0;
    var stopped = 0;
    final controller = TextEditingController(text: '写了一半');
    addTearDown(controller.dispose);

    Widget build({required bool busy, required bool withStop}) =>
        ComposerField(
          value: controller.text,
          controller: controller,
          onValueChange: (_) {},
          placeholder: '说点什么',
          onMicTap: () {},
          micContentDescription: '语音输入',
          onSubmit: () => sent++,
          showMic: false,
          busy: busy,
          onStop: withStop ? () => stopped++ : null,
          stopLabel: '停止生成',
          sendKey: const ValueKey('test-send'),
          stopKey: const ValueKey('test-stop'),
        );

    await pumpComposer(tester, build(busy: false, withStop: true));
    final sendRect = tester.getRect(find.byKey(const ValueKey('test-send')));
    expect(sendRect.width, greaterThanOrEqualTo(44));

    await pumpComposer(tester, build(busy: true, withStop: true));
    final stop = find.byKey(const ValueKey('test-stop'));
    expect(stop, findsOneWidget);
    expect(find.byKey(const ValueKey('test-send')), findsNothing);
    expect(find.byTooltip('发送'), findsNothing);
    expect(find.byTooltip('停止生成'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(ComposerField), matching: stop),
      findsOneWidget,
      reason: '停止钮在同一个框内位置',
    );
    final stopRect = tester.getRect(stop);
    expect(stopRect.left, closeTo(sendRect.left, 0.5));
    expect(stopRect.top, closeTo(sendRect.top, 0.5));
    expect(stopRect.size, sendRect.size);

    await tester.tap(stop);
    await tester.pump();
    expect(stopped, 1);
    expect(sent, 0, reason: 'busy 时点按不得触发发送');
  });

  testWidgets('busy 但未给 onStop：不显示停止钮也不显示发送钮（不造假按钮）', (tester) async {
    await pumpComposer(
      tester,
      ComposerField(
        value: '文本',
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () {},
        showMic: false,
        busy: true,
        stopLabel: '停止生成',
        sendKey: const ValueKey('test-send'),
      ),
    );
    expect(find.byKey(const ValueKey('test-send')), findsNothing);
    expect(find.byKey(const ValueKey('test-stop')), findsNothing);
    expect(find.byTooltip('停止生成'), findsNothing);
    expect(find.byTooltip('发送'), findsNothing);
  });

  testWidgets('inlineSend=false（ChatComposerBar 等既有调用方）：框内不渲染发送钮', (
    tester,
  ) async {
    final controller = TextEditingController(text: '文字');
    addTearDown(controller.dispose);
    await pumpComposer(
      tester,
      ComposerField(
        value: '文字',
        controller: controller,
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () {},
        inlineSend: false,
        showMic: true,
      ),
    );
    expect(find.byTooltip('发送'), findsNothing);
    expect(find.byTooltip('语音输入'), findsOneWidget);
  });

  testWidgets('禁用态（enabled=false + busy）：输入框可见但禁用并压暗（底座 token），停止钮仍可用且位置不变', (
    tester,
  ) async {
    var stopped = 0;
    final controller = TextEditingController(text: '流式生成中');
    addTearDown(controller.dispose);

    // 常态（可输入）与流式中（禁用 + 停止）对照：停止钮与发送钮同一位置。
    await pumpComposer(
      tester,
      ComposerField(
        value: controller.text,
        controller: controller,
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () {},
        showMic: false,
        busy: true,
        enabled: false,
        onStop: () => stopped++,
        stopLabel: '停止生成',
        stopKey: const ValueKey('test-stop'),
        sendKey: const ValueKey('test-send'),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isFalse, reason: '流式中输入框禁用（可见但不可输入）');
    expect(find.byKey(const ValueKey('test-send')), findsNothing);
    final stop = find.byKey(const ValueKey('test-stop'));
    expect(stop, findsOneWidget);
    final stopRect = tester.getRect(stop);
    expect(stopRect.width, greaterThanOrEqualTo(44));
    expect(stopRect.height, greaterThanOrEqualTo(44));
    await tester.tap(stop);
    await tester.pump();
    expect(stopped, 1, reason: '停止钮不被置灰误伤');

    // 禁用态提示文案走底座禁用 token（不是正常色，也不是直接消失）。
    final context = tester.element(find.byType(TextField));
    expect(
      field.decoration?.hintStyle?.color,
      themedDisabledContentColor(context),
    );

    // 恢复可用（非 busy + enabled）：发送钮出现在同一槽位（与停止钮中心一致）。
    await pumpComposer(
      tester,
      ComposerField(
        value: controller.text,
        controller: controller,
        onValueChange: (_) {},
        placeholder: '说点什么',
        onMicTap: () {},
        micContentDescription: '语音输入',
        onSubmit: () {},
        showMic: false,
        sendKey: const ValueKey('test-send'),
      ),
    );
    final send = find.byKey(const ValueKey('test-send'));
    expect(send, findsOneWidget);
    final sendCenter = tester.getCenter(send);
    expect(sendCenter.dx, closeTo(stopRect.center.dx, 0.01));
    expect(sendCenter.dy, closeTo(stopRect.center.dy, 0.01));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
  });
}
