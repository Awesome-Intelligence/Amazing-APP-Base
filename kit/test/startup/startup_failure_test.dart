import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  group('classifyStartupFailure', () {
    test('格式异常 → dataCorrupted', () {
      expect(
        classifyStartupFailure(const FormatException('bad json')),
        StartupFailureKind.dataCorrupted,
      );
    });

    test('磁盘/权限/插件异常 → storageUnavailable', () {
      expect(
        classifyStartupFailure(Exception('Permission denied')),
        StartupFailureKind.storageUnavailable,
      );
      expect(
        classifyStartupFailure(Exception('No such file or directory')),
        StartupFailureKind.storageUnavailable,
      );
      expect(
        classifyStartupFailure(StateError('storage unavailable')),
        StartupFailureKind.storageUnavailable,
      );
    });

    test('带分类的 StartupFailure 原样返回；其余 → unknown', () {
      expect(
        classifyStartupFailure(
          const StartupFailure(StartupFailureKind.dataCorrupted, 'x'),
        ),
        StartupFailureKind.dataCorrupted,
      );
      expect(
        classifyStartupFailure(Exception('boom')),
        StartupFailureKind.unknown,
      );
    });
  });

  group('启动错误文案（KitStrings）', () {
    test('四语言都有标题/重试/原因；分类文案互不相同', () {
      for (final strings in [
        KitStrings.chinese,
        KitStrings.traditionalChinese,
        KitStrings.english,
        KitStrings.japanese,
      ]) {
        expect(strings.startupErrorTitle, isNotEmpty);
        expect(strings.startupErrorRetry, isNotEmpty);
        final messages = {
          for (final kind in StartupFailureKind.values)
            strings.startupErrorMessage(kind),
        };
        expect(messages.length, StartupFailureKind.values.length);
        expect(messages.every((m) => m.isNotEmpty), isTrue);
      }
      expect(KitStrings.english.startupErrorRetry, 'Try again');
    });
  });
}
