import 'dart:convert';
import 'dart:typed_data';

import 'package:demo/map/map_model.dart';
import 'package:demo/map/map_page.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';

final Uint8List _transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

/// 内存瓦片：widget test 里不能真的去拉网络图片。
class _MemoryTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_transparentPng);
}

void main() {
  testWidgets('从目录页进入地图：先弹联网同意，不加载瓦片', (tester) async {
    await pumpDemoApp(tester);
    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('地图'));
    await tester.pumpAndSettle();

    expect(find.byType(MapPage), findsOneWidget);
    expect(find.text('使用地图前需要你的同意'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同意后渲染地图与点位，支持选点聚焦和卫星图切换', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MapPage(tileProvider: _MemoryTileProvider())),
    );
    await tester.pumpAndSettle();

    expect(find.text('使用地图前需要你的同意'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);

    await tester.tap(find.text('同意并加载地图'));
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    for (final p in kDemoMapPoints) {
      expect(find.text(p.title), findsOneWidget);
    }
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

    await tester.tap(find.text('故宫博物院'));
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '故宫博物院'),
    );
    expect(chip.selected, isTrue);

    await tester.tap(find.byTooltip('切换卫星图'));
    await tester.pumpAndSettle();
    expect(find.text('© Esri World Imagery'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  test('示例点位 id 唯一且坐标在中国范围内', () {
    final ids = kDemoMapPoints.map((p) => p.id).toSet();
    expect(ids.length, kDemoMapPoints.length);
    for (final p in kDemoMapPoints) {
      expect(p.latitude, inInclusiveRange(18.0, 54.0));
      expect(p.longitude, inInclusiveRange(73.0, 135.0));
    }
  });
}
