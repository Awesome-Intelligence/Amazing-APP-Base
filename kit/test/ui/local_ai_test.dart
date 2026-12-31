import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpInShell(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    IosPalette palette = IosPalette.system,
    AppLanguage language = AppLanguage.chinese,
    ThemeStyle style = ThemeStyle.ios26,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          themeStyle: style,
          language: language,
          appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
        ),
        themeOptions: ThemeOptions(iosPalette: palette),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('LocalAiToggleRow', () {
    testWidgets('默认文案走 KitStrings；点击整行回调新值；语义为开关', (tester) async {
      final handle = tester.ensureSemantics();
      var value = false;
      await pumpInShell(
        tester,
        LocalAiToggleRow(isChecked: false, onCheckedChange: (v) => value = v),
      );
      expect(find.text('本地 AI'), findsOneWidget);
      expect(find.text('模型和对话都在本机处理，不上传'), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(LocalAiToggleRow)),
        isSemantics(
          label: '本地 AI, 模型和对话都在本机处理，不上传',
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text('本地 AI'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      handle.dispose();
    });

    testWidgets('自定义标题/副标题与英文', (tester) async {
      await pumpInShell(
        tester,
        LocalAiToggleRow(
          isChecked: true,
          title: 'Custom',
          subtitle: 'Sub',
          onCheckedChange: (_) {},
        ),
        language: AppLanguage.english,
      );
      expect(find.text('Custom'), findsOneWidget);
      expect(find.text('Sub'), findsOneWidget);
    });
  });

  group('LocalAiStatusRow', () {
    testWidgets('五态 + error 各有标题与原因说明', (tester) async {
      const cases = <(LocalModelState, String, String)>[
        (LocalModelNotDownloaded(), '未下载', '下载模型后即可离线使用'),
        (LocalModelDownloading(0.4), '下载中', '模型正在下载，完成后可离线使用'),
        (LocalModelReady(), '就绪', '模型已就绪，可离线使用'),
        (LocalModelDeviceUnsupported('noBridge'), '设备不支持', '尚未接入本机原生能力'),
        (LocalModelThermalThrottled(), '设备发热', '设备温度偏高'),
        (LocalModelError('boom'), '本地模型异常', 'boom'),
      ];
      for (final (state, title, detail) in cases) {
        await pumpInShell(tester, LocalAiStatusRow(state: state));
        expect(find.text(title), findsOneWidget, reason: state.name);
        expect(find.textContaining(detail), findsOneWidget, reason: state.name);
      }
    });

    testWidgets('英文文案与 44pt 语义', (tester) async {
      await pumpInShell(
        tester,
        const LocalAiStatusRow(state: LocalModelReady()),
        language: AppLanguage.english,
      );
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('The model is ready for offline use'), findsOneWidget);
      final size = tester.getSize(find.byType(LocalAiStatusRow));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  group('LocalAiDownloadPrompt', () {
    testWidgets('展示模型名、大小、Wi‑Fi 提示；下载/稍后回调', (tester) async {
      var downloaded = 0;
      var later = 0;
      await pumpInShell(
        tester,
        LocalAiDownloadPrompt(
          modelName: 'Demo Local 1.7B · 4-bit',
          modelSizeBytes: 984 * 1024 * 1024,
          onDownload: () => downloaded++,
          onLater: () => later++,
        ),
      );
      expect(find.text('下载本地模型'), findsOneWidget);
      expect(
        find.text('Demo Local 1.7B · 4-bit（984 MB）需要下载到本机后才能离线使用。'),
        findsOneWidget,
      );
      expect(find.text('建议连接 Wi‑Fi 下载，避免消耗蜂窝流量'), findsOneWidget);
      expect(find.text('下载'), findsOneWidget);
      expect(find.text('稍后'), findsOneWidget);

      await tester.tap(find.text('下载'));
      await tester.pumpAndSettle();
      expect(downloaded, 1);
      await tester.tap(find.text('稍后'));
      await tester.pumpAndSettle();
      expect(later, 1);
      // 主按钮与文字按钮触控热区均 ≥44pt。
      expect(
        tester.getSize(find.widgetWithText(PrimaryButton, '下载')).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.getSize(find.byType(TextActionButton)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('英文文案', (tester) async {
      await pumpInShell(
        tester,
        LocalAiDownloadPrompt(
          modelName: 'M',
          modelSizeBytes: 2 * 1024 * 1024 * 1024,
          onDownload: () {},
          onLater: () {},
        ),
        language: AppLanguage.english,
      );
      expect(find.text('Download on-device model'), findsOneWidget);
      expect(
        find.text(
          'M (2.0 GB) needs to be downloaded to this device for offline use.',
        ),
        findsOneWidget,
      );
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
    });
  });

  group('LocalAiDownloadProgress', () {
    testWidgets('百分比、进度条数值、取消回调', (tester) async {
      var cancelled = 0;
      await pumpInShell(
        tester,
        LocalAiDownloadProgress(
          modelName: 'Demo Local',
          progress: 0.42,
          onCancel: () => cancelled++,
        ),
      );
      expect(find.text('正在下载 Demo Local'), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);
      final bar = tester.widget<LinearProgressBar>(
        find.byType(LinearProgressBar),
      );
      expect(bar.progress, 0.42);
      await tester.tap(find.text('取消下载'));
      await tester.pumpAndSettle();
      expect(cancelled, 1);
      expect(
        tester.getSize(find.byType(SmallSecondaryButton)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('越界进度被夹到 100%', (tester) async {
      await pumpInShell(
        tester,
        LocalAiDownloadProgress(modelName: 'M', progress: 1.7, onCancel: () {}),
      );
      expect(find.text('100%'), findsOneWidget);
    });

    testWidgets('英文文案', (tester) async {
      await pumpInShell(
        tester,
        LocalAiDownloadProgress(modelName: 'M', progress: 0.1, onCancel: () {}),
        language: AppLanguage.english,
      );
      expect(find.text('Downloading M'), findsOneWidget);
      expect(find.text('Cancel download'), findsOneWidget);
    });
  });

  group('双配色 × 明暗渲染', () {
    for (final dark in [false, true]) {
      for (final palette in IosPalette.values) {
        testWidgets(
          'ios26 ${dark ? 'dark' : 'light'} ${palette.name} 全部组件无异常',
          (tester) async {
            await pumpInShell(
              tester,
              Column(
                children: [
                  LocalAiToggleRow(isChecked: true, onCheckedChange: (_) {}),
                  const LocalAiStatusRow(state: LocalModelNotDownloaded()),
                  const LocalAiStatusRow(state: LocalModelDownloading(0.5)),
                  const LocalAiStatusRow(state: LocalModelReady()),
                  const LocalAiStatusRow(
                    state: LocalModelDeviceUnsupported('noBridge'),
                  ),
                  const LocalAiStatusRow(state: LocalModelThermalThrottled()),
                  const LocalAiStatusRow(state: LocalModelError('x')),
                  LocalAiDownloadPrompt(
                    modelName: 'Demo Local 1.7B · 4-bit',
                    modelSizeBytes: 984 * 1024 * 1024,
                    onDownload: () {},
                    onLater: () {},
                  ),
                  LocalAiDownloadProgress(
                    modelName: 'Demo Local 1.7B · 4-bit',
                    progress: 0.64,
                    onCancel: () {},
                  ),
                ],
              ),
              dark: dark,
              palette: palette,
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(LocalAiStatusRow), findsNWidgets(6));
          },
        );
      }
    }

    testWidgets('swiss / eInk 其它主题样式也不崩', (tester) async {
      for (final style in [ThemeStyle.swiss, ThemeStyle.eInk]) {
        await pumpInShell(
          tester,
          Column(
            children: [
              LocalAiToggleRow(isChecked: false, onCheckedChange: (_) {}),
              const LocalAiStatusRow(state: LocalModelReady()),
              LocalAiDownloadProgress(
                modelName: 'M',
                progress: 0.3,
                onCancel: () {},
              ),
            ],
          ),
          style: style,
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  test('formatLocalModelSize', () {
    expect(formatLocalModelSize(984 * 1024 * 1024), '984 MB');
    expect(formatLocalModelSize(1200 * 1024 * 1024), '1.2 GB');
    expect(formatLocalModelSize(2 * 1024 * 1024 * 1024), '2.0 GB');
    expect(formatLocalModelSize(12 * 1024 * 1024 * 1024), '12 GB');
  });
}
