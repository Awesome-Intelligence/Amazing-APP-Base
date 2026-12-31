import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';

/// 模型供应商文案：四语言齐全、英文不落中文、状态/错误分类全覆盖。
void main() {
  final languages = <KitStrings>[
    KitStrings.chinese,
    KitStrings.traditionalChinese,
    KitStrings.english,
    KitStrings.japanese,
  ];

  List<String> valuesOf(KitStrings s) {
    final custom = providerPresetById(customEndpointPresetId)!;
    return [
      s.aiProvidersSection,
      s.aiProviderRowTitle,
      s.aiModelRowTitle,
      s.aiProviderStatusRowTitle,
      s.aiCustomEndpointLabel,
      s.aiCustomEndpointSubtitle,
      s.aiProviderLabel(custom),
      s.aiProviderSubtitle(custom),
      s.aiCustomBaseUrlLabel,
      s.aiCustomBaseUrlHint,
      s.aiCustomBaseUrlHelper,
      s.aiCustomModelIdLabel,
      s.aiCustomModelIdHint,
      s.aiApiKeyLabel,
      s.aiApiKeyHint,
      s.aiApiKeyNotSet,
      s.aiApiKeySaved('sk-••••••1234'),
      s.aiApiKeyConsoleHint('platform.deepseek.com'),
      s.aiApiKeySecurityNote,
      s.aiApiKeyShow,
      s.aiApiKeyHide,
      s.aiConnectionTestButton,
      s.aiConnectionTesting,
      s.aiConnectionTestIdle,
      s.aiConnectionTestIdleDetail,
      s.aiConnectionSuccessDetail(123),
      s.aiConnectionSuccessDetail(null),
      s.aiProviderStatusNotConfigured,
      s.aiProviderStatusConfigured,
      s.aiProviderStatusVerified,
      s.aiProviderStatusFailed,
      s.aiConnectionServerMessage('boom'),
      s.aiContextValue('1M'),
      s.aiContextUnknown,
      s.aiProviderPickerTitle,
      s.aiModelPickerTitle,
      for (final status in AiConnectionTestStatus.values) ...[
        s.aiConnectionStatusTitle(status),
        s.aiConnectionStatusDetail(status),
      ],
      for (final status in AiProviderStatus.values) s.aiProviderStatusText(status),
    ];
  }

  test('四语言每条都有值；英文不落中文', () {
    final zh = KitStrings.chinese;
    final zhValues = valuesOf(zh);
    for (final s in languages) {
      final values = valuesOf(s);
      expect(values.length, zhValues.length);
      for (final value in values) {
        expect(value.trim(), isNotEmpty);
      }
    }
    final en = valuesOf(KitStrings.english);
    // 技术名词/URL 四语言刻意一致（Base URL / API Key 等），不参与差异断言。
    const sameAcrossLanguages = {'Base URL', 'https://example.com/v1', 'API Key'};
    for (var i = 0; i < zhValues.length; i++) {
      if (sameAcrossLanguages.contains(zhValues[i])) continue;
      expect(en[i], isNot(zhValues[i]), reason: '英文条目 $i 仍是中文');
      expect(en[i], isNot(contains('模型')), reason: '英文条目 $i 含中文');
    }
    expect(
      KitStrings.traditionalChinese.aiProvidersSection,
      isNot(zh.aiProvidersSection),
    );
  });

  test('关键文案精确值（简中 / 英文）', () {
    expect(KitStrings.chinese.aiProvidersSection, '模型供应商');
    expect(KitStrings.english.aiProvidersSection, 'Model providers');
    expect(KitStrings.chinese.aiCustomEndpointLabel, '自定义端点');
    expect(KitStrings.english.aiCustomEndpointLabel, 'Custom endpoint');
    expect(
      KitStrings.chinese.aiProviderLabel(providerPresetById(customEndpointPresetId)!),
      '自定义端点',
    );
    expect(
      KitStrings.english.aiProviderLabel(providerPresetById('deepseek')!),
      'DeepSeek',
    );
    expect(KitStrings.chinese.aiConnectionSuccessDetail(120), '连接正常 120 ms');
    expect(KitStrings.english.aiConnectionSuccessDetail(120), 'Connected 120 ms');
    expect(
      KitStrings.chinese.aiConnectionStatusTitle(AiConnectionTestStatus.unauthorized),
      '鉴权失败',
    );
    expect(
      KitStrings.chinese.aiContextValue('1M'),
      '上下文 1M',
    );
    expect(KitStrings.chinese.aiContextUnknown, '上下文待核实');
  });
}
