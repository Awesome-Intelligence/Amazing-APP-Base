import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show TtsUnavailableException;
import 'package:kit/kit_ui.dart';

/// 系统朗读平台通道契约：`speak {text, language}` / `stop`；
/// 缺通道时抛 `TtsUnavailableException`（调用方明确提示，不假装在播）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kit/tts');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('speak 透传 text 与 language；stop 调用 stop 且容错', (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
    const service = MethodChannelTtsService();
    await service.speak('你好', languageTag: 'zh-CN');
    await service.speak('hi');
    await service.stop();

    expect(calls.map((c) => c.method).toList(), ['speak', 'speak', 'stop']);
    expect(calls[0].arguments, {'text': '你好', 'language': 'zh-CN'});
    expect(calls[1].arguments, {'text': 'hi'});
  });

  testWidgets('缺原生通道：speak 抛 TtsUnavailableException，stop 静默', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw MissingPluginException();
        });
    const service = MethodChannelTtsService();
    await expectLater(
      service.speak('你好'),
      throwsA(isA<TtsUnavailableException>()),
    );
    await service.stop(); // 不抛
  });

  testWidgets('平台报错：speak 转成 TtsUnavailableException', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'engine_init', message: 'tts init failed');
        });
    const service = MethodChannelTtsService();
    await expectLater(
      service.speak('你好'),
      throwsA(
        isA<TtsUnavailableException>().having(
          (Object? e) => (e! as TtsUnavailableException).message,
          'message',
          contains('tts init failed'),
        ),
      ),
    );
  });
}
