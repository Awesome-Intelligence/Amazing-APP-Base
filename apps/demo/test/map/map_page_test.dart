import 'package:demo/map/map_model.dart';
import 'package:demo/map/map_page.dart';
import 'package:demo/map/tencent_map_adapter.dart';
import 'package:demo/map/tencent_map_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tencent_map/flutter_tencent_map.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';

void main() {
  testWidgets('从目录页进入地图：未注入 Key 时给出配置指引', (tester) async {
    await pumpDemoApp(tester);
    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('地图'));
    await tester.pumpAndSettle();

    expect(find.byType(MapPage), findsOneWidget);
    expect(find.text('尚未配置腾讯位置服务 Key'), findsOneWidget);
    expect(find.textContaining('TENCENT_MAP_ANDROID_KEY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('有 Key 时先弹隐私同意，同意后按合规顺序初始化并挂载地图',
      (tester) async {
    final calls = <String>[];
    const channel = MethodChannel('com.tencent.map/initializer');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        calls.add(call.method);
        if (call.method == 'setAgreePrivacy') {
          expect(call.arguments, {'agreePrivacy': true});
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      const MaterialApp(
        home: MapPage(
          config: TencentMapConfig(androidKey: 'test-key', iosKey: 'test-key'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('使用地图前需要你的同意'), findsOneWidget);
    expect(find.text('同意并加载地图'), findsOneWidget);
    // 同意之前绝不能初始化 SDK 或创建原生地图视图。
    expect(calls, isEmpty);
    expect(find.byType(NativeTencentMapView), findsNothing);

    await tester.tap(find.text('同意并加载地图'));
    await tester.pumpAndSettle();

    expect(calls, ['setAgreePrivacy', 'start']);
    expect(find.byType(NativeTencentMapView), findsOneWidget);
    expect(find.byType(TencentMap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('示例点位 id 唯一且坐标在 GCJ-02 中国范围内', () {
    final ids = kDemoMapPoints.map((p) => p.id).toSet();
    expect(ids.length, kDemoMapPoints.length);
    for (final p in kDemoMapPoints) {
      expect(p.latitude, inInclusiveRange(18.0, 54.0));
      expect(p.longitude, inInclusiveRange(73.0, 135.0));
    }
  });
}
