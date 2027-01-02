import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 通用消息操作行 `KitMessageActionBar` + 消息原位编辑态 `KitMessageEditField` 单测：
/// - 动作显示 / 显隐 / 禁用 / 激活态、点击回调、44pt 触控热区、无障碍标签；
/// - 编辑态预填原文、取消回调、空内容禁用保存、保存回传去空白文本。
void main() {
  Future<void> pumpInApp(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      KitApp(
        style: ThemeStyle.ios26,
        themeOptions: const ThemeOptions(themeStyles: {ThemeStyle.ios26}),
        home: Scaffold(body: Center(child: home)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('操作行：三动作渲染、点击回调、44pt 热区与无障碍标签', (tester) async {
    var copied = 0;
    var regenerated = 0;
    var spoke = 0;
    await pumpInApp(
      tester,
      KitMessageActionBar(
        actions: [
          KitMessageAction(
            id: 'copy',
            label: '复制整答',
            icon: Icons.content_copy,
            key: const ValueKey('act-copy'),
            onPressed: () => copied++,
          ),
          KitMessageAction(
            id: 'regenerate',
            label: '重新生成',
            icon: Icons.refresh,
            key: const ValueKey('act-regenerate'),
            onPressed: () => regenerated++,
          ),
          KitMessageAction(
            id: 'speak',
            label: '朗读',
            icon: Icons.volume_up_outlined,
            key: const ValueKey('act-speak'),
            onPressed: () => spoke++,
          ),
        ],
      ),
    );

    expect(find.byKey(const ValueKey('act-copy')), findsOneWidget);
    expect(find.byKey(const ValueKey('act-regenerate')), findsOneWidget);
    expect(find.byKey(const ValueKey('act-speak')), findsOneWidget);

    // 触控热区 ≥ 44×44pt（HIG）。
    for (final key in const [
      ValueKey('act-copy'),
      ValueKey('act-regenerate'),
      ValueKey('act-speak'),
    ]) {
      final size = tester.getSize(find.byKey(key));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }

    await tester.tap(find.byKey(const ValueKey('act-copy')));
    await tester.tap(find.byKey(const ValueKey('act-regenerate')));
    await tester.tap(find.byKey(const ValueKey('act-speak')));
    expect(copied, 1);
    expect(regenerated, 1);
    expect(spoke, 1);

    // 无障碍标签（读屏名）。
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel('复制整答'),
      findsOneWidget,
      reason: '每个动作都要有可读的无障碍标签',
    );
    expect(find.bySemanticsLabel('重新生成'), findsOneWidget);
    expect(find.bySemanticsLabel('朗读'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('操作行：visible=false 不占位；enabled=false 不可点；active 换强调色与选中语义', (
    tester,
  ) async {
    var disabledTaps = 0;
    await pumpInApp(
      tester,
      KitMessageActionBar(
        actions: [
          KitMessageAction(
            id: 'copy',
            label: '复制整答',
            icon: Icons.content_copy,
            key: const ValueKey('act-copy'),
            visible: false,
            onPressed: () => disabledTaps++,
          ),
          KitMessageAction(
            id: 'regenerate',
            label: '重新生成',
            icon: Icons.refresh,
            key: const ValueKey('act-regenerate'),
            enabled: false,
            onPressed: () => disabledTaps++,
          ),
          KitMessageAction(
            id: 'speak',
            label: '停止朗读',
            icon: Icons.stop_circle_outlined,
            key: const ValueKey('act-speak'),
            active: true,
            onPressed: () {},
          ),
        ],
      ),
    );

    expect(find.byKey(const ValueKey('act-copy')), findsNothing, reason: '隐藏动作不占位');
    await tester.tap(find.byKey(const ValueKey('act-regenerate')));
    await tester.pump();
    expect(disabledTaps, 0, reason: '禁用动作不响应点击');

    // 激活态图标用强调色 + 浅底圆点（不只是颜色：图标由调用方换成停止图标）。
    final tokens = KitTheme.of(tester.element(find.byKey(const ValueKey('act-speak'))));
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('act-speak')),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, tokens.colorScheme.primary);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('act-speak'))),
      isSemantics(
        label: '停止朗读',
        isButton: true,
        isSelected: true,
        isEnabled: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('操作行：全部隐藏时收成空', (tester) async {
    await pumpInApp(
      tester,
      const KitMessageActionBar(
        actions: [
          KitMessageAction(
            id: 'copy',
            label: '复制',
            icon: Icons.content_copy,
            visible: false,
            onPressed: null,
          ),
        ],
      ),
    );
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(KitMessageActionBar), findsOneWidget);
  });

  testWidgets('编辑态：预填原文、空内容禁用保存、取消回调、保存回传去空白文本', (tester) async {
    var cancelled = 0;
    String? saved;
    await pumpInApp(
      tester,
      KitMessageEditField(
        initialText: '原问题',
        cancelLabel: '取消',
        saveLabel: '保存并重答',
        onCancel: () => cancelled++,
        onSave: (value) => saved = value,
      ),
    );

    final field = find.byKey(KitMessageEditField.fieldKey);
    expect(field, findsOneWidget);
    expect(find.text('原问题'), findsOneWidget, reason: '编辑态预填原提问');

    // 清空 → 保存禁用（空内容不可提交）。
    await tester.enterText(
      find.descendant(of: field, matching: find.byType(TextField)),
      '   ',
    );
    await tester.pump();
    await tester.tap(find.byKey(KitMessageEditField.saveKey));
    await tester.pump();
    expect(saved, isNull, reason: '空内容不可提交');

    // 改文字 → 保存回传去首尾空白后的文本。
    await tester.enterText(
      find.descendant(of: field, matching: find.byType(TextField)),
      '  改后的问题  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(KitMessageEditField.saveKey));
    await tester.pump();
    expect(saved, '改后的问题');

    // 取消：只回调，不保存。
    await tester.tap(find.byKey(KitMessageEditField.cancelKey));
    await tester.pump();
    expect(cancelled, 1);
    expect(saved, '改后的问题');
  });

  testWidgets('编辑态：busy 时保存不可点', (tester) async {
    var saved = 0;
    await pumpInApp(
      tester,
      KitMessageEditField(
        initialText: '原问题',
        cancelLabel: '取消',
        saveLabel: '保存',
        busy: true,
        onCancel: () {},
        onSave: (_) => saved++,
      ),
    );
    await tester.tap(find.byKey(KitMessageEditField.saveKey));
    await tester.pump();
    expect(saved, 0);
  });
}
