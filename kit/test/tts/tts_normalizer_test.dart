import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// TTS 前文本规范化用例集（用 2026-12-31 spike 存疑清单做用例）：
/// 87.5 MB、v2.1.3、API、gRPC、SQLite、FFmpeg + 百分比 / 日期 / 千分位 / 单位 /
/// 非中文不改写 / 显示文本不变。
void main() {
  const normalizer = TtsTextNormalizer();

  String speak(String text, {String languageTag = 'zh-CN'}) =>
      normalizer.normalize(text, languageTag: languageTag).spokenText;

  group('spike 存疑项：数字 / 版本号 / 单位 / 英文缩写', () {
    test('87.5 MB → 八十七点五兆字节', () {
      final result = normalizer.normalize('模型包一共 87.5 MB。');
      expect(result.spokenText, '模型包一共 八十七点五兆字节。');
      expect(result.displayText, '模型包一共 87.5 MB。');
    });

    test('v2.1.3 → 版本二点一点三（小写 v 与裸版本号都处理）', () {
      expect(speak('这次更新到 v2.1.3。'), '这次更新到 版本二点一点三。');
      expect(speak('现在升级到 V1.12.0 了。'), '现在升级到 版本一点一二点零 了。');
      expect(speak('版本 2.1.3 修复了问题。'), '版本 二点一点三 修复了问题。');
    });

    test('API → 接口；gRPC / HTTP 逐字母隔开', () {
      expect(speak('API 和 gRPC 都走 HTTP。'), '接口 和 G R P C 都走 H T T P。');
      expect(speak('用 API 拉数据。'), '用 接口 拉数据。');
      expect(speak('HTTPS 加密传输。'), 'H T T P S 加密传输。');
    });

    test('SQLite / FFmpeg 白名单读法', () {
      expect(speak('SQLite 存本地数据，FFmpeg 负责转码。'), 'S Q 莱特 存本地数据，F F M P E G 负责转码。');
      expect(speak('sqlite 和 ffmpeg'), 'S Q 莱特 和 F F M P E G');
    });

    test('百分比 → 百分之…', () {
      expect(speak('提升了 12.5%。'), '提升了 百分之十二点五。');
      expect(speak('占比 50％'), '占比 百分之五十');
      expect(speak('0.5%'), '百分之零点五');
    });

    test('日期：ISO 与中文年月日', () {
      expect(speak('2026-01-02 发布'), '二零二六年一月二日 发布');
      expect(speak('2026/12/31 收盘'), '二零二六年十二月三十一日 收盘');
      expect(speak('2026年1月2日 开会'), '二零二六年一月二日 开会');
    });

    test('常见单位与千分位', () {
      expect(speak('手机 5000 mAh，屏幕 6.7 cm'), '手机 五千毫安时，屏幕 六点七厘米');
      expect(speak('网速 100 MHz'), '网速 一百兆赫兹');
      expect(speak('延迟 200 ms'), '延迟 二百毫秒');
      expect(speak('约 1,234 人'), '约 一千二百三十四 人');
      expect(speak('气温 36℃'), '气温 三十六摄氏度');
    });
  });

  group('边界与不变式', () {
    test('普通中文句子原样返回；非中文语言不改写', () {
      expect(speak('今天天气不错，出门走走。'), '今天天气不错，出门走走。');
      expect(
        normalizer.normalize('87.5 MB 和 API', languageTag: 'en-US'),
        const TtsNormalizedText(
          displayText: '87.5 MB 和 API',
          spokenText: '87.5 MB 和 API',
        ),
      );
    });

    test('数字读法覆盖零与万/亿组合', () {
      expect(speak('一共 10005 个'), '一共 一万零五 个');
      expect(speak('一共 12000 个'), '一共 一万二千 个');
      expect(speak('一共 100000 个'), '一共 十万 个');
      expect(speak('一共 100000001 个'), '一共 一亿零一 个');
      expect(speak('一共 10 个'), '一共 十 个');
      expect(speak('一共 101 个'), '一共 一百零一 个');
    });

    test('TtsNormalizedText 相等语义与 toString', () {
      const a = TtsNormalizedText(displayText: 'd', spokenText: 's');
      const b = TtsNormalizedText(displayText: 'd', spokenText: 's');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.toString(), contains('display: d'));
      expect(const TtsTextNormalizer().speakable('API'), '接口');
    });
  });
}
