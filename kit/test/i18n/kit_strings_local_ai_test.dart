import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';

/// 本地 AI 通用文案：四语言齐全、英文不落中文、状态标题/说明覆盖五态 + error。
void main() {
  final languages = <KitStrings>[
    KitStrings.chinese,
    KitStrings.traditionalChinese,
    KitStrings.english,
    KitStrings.japanese,
  ];

  test('四语言每条都有值；英文与简中不同；繁中/日文与简中区分', () {
    final zh = KitStrings.chinese;
    List<String> valuesOf(KitStrings s) => [
      s.localAiTitle,
      s.localAiToggleSubtitle,
      s.localAiOnDeviceNotice,
      s.localAiStateNotDownloaded,
      s.localAiStateDownloading,
      s.localAiStateReady,
      s.localAiStateUnsupported,
      s.localAiStateThermal,
      s.localAiStateError,
      s.localAiStateNotDownloadedDetail,
      s.localAiStateDownloadingDetail,
      s.localAiStateReadyDetail,
      s.localAiStateThermalDetail,
      s.localAiStateErrorDetail('x'),
      s.localAiUnsupportedReason('noBridge'),
      s.localAiUnsupportedReason('lowMemory'),
      s.localAiUnsupportedReason('osVersion'),
      s.localAiUnsupportedReason('other'),
      s.localAiDownloadPromptTitle,
      s.localAiDownloadPromptMessage('M', '1 GB'),
      s.localAiDownloadWifiHint,
      s.localAiDownloadAction,
      s.localAiDownloadLater,
      s.localAiDownloadProgressTitle('M'),
      s.localAiCancelDownload,
    ];
    final zhValues = valuesOf(zh);
    for (final s in languages) {
      final values = valuesOf(s);
      expect(values.length, zhValues.length);
      for (final value in values) {
        expect(value.trim(), isNotEmpty);
      }
    }
    final enValues = valuesOf(KitStrings.english);
    for (var i = 0; i < zhValues.length; i++) {
      expect(enValues[i], isNot(zhValues[i]), reason: '英文条目 $i 仍是中文');
    }
    expect(valuesOf(KitStrings.traditionalChinese)[0], isNot(zh.localAiTitle));
    expect(valuesOf(KitStrings.japanese)[0], isNot(zh.localAiTitle));
  });

  test('状态标题 + 原因说明覆盖五态与 error（四语言）', () {
    const states = <LocalModelState>[
      LocalModelNotDownloaded(),
      LocalModelDownloading(0.5),
      LocalModelReady(),
      LocalModelDeviceUnsupported('noBridge'),
      LocalModelThermalThrottled(),
      LocalModelError('boom'),
    ];
    for (final s in languages) {
      for (final state in states) {
        expect(s.localAiStateTitle(state).trim(), isNotEmpty);
        expect(s.localAiStateDetail(state).trim(), isNotEmpty);
      }
    }
    expect(KitStrings.chinese.localAiStateTitle(const LocalModelReady()), '就绪');
    expect(
      KitStrings.english.localAiStateTitle(const LocalModelReady()),
      'Ready',
    );
    expect(
      KitStrings.chinese.localAiStateDetail(
        const LocalModelDeviceUnsupported('noBridge'),
      ),
      contains('原生'),
    );
    expect(
      KitStrings.chinese.localAiStateDetail(const LocalModelError('boom')),
      contains('boom'),
    );
  });
}
