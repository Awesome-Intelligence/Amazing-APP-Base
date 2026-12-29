/// 地图示例的数据模型 —— 纯 Dart，不依赖任何平台插件。
///
/// 底图用 OpenStreetMap，坐标是 WGS-84；如果业务数据来自国内地图
/// （GCJ-02），需要先做坐标转换再打点。
library;

/// 一个地图点位（WGS-84）。
class MapPoint {
  const MapPoint({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.title,
    this.snippet,
  });

  final String id;
  final double latitude;
  final double longitude;
  final String title;
  final String? snippet;
}

/// 与地图实现解耦的相机操作，页面只认这个接口。
abstract class MapCameraController {
  Future<void> zoomIn();

  Future<void> zoomOut();

  Future<void> focusOn(MapPoint point);
}

/// 示例默认中心：北京天安门（WGS-84）。
const MapPoint kMapDefaultCenter = MapPoint(
  id: 'tiananmen',
  latitude: 39.9087,
  longitude: 116.3975,
  title: '天安门',
  snippet: '北京市东城区',
);

/// 示例点位（WGS-84，公开地标）。
const List<MapPoint> kDemoMapPoints = [
  kMapDefaultCenter,
  MapPoint(
    id: 'forbidden_city',
    latitude: 39.9163,
    longitude: 116.3972,
    title: '故宫博物院',
    snippet: '北京市东城区景山前街 4 号',
  ),
  MapPoint(
    id: 'jingshan',
    latitude: 39.9242,
    longitude: 116.3968,
    title: '景山公园',
    snippet: '北京市西城区景山西街 44 号',
  ),
];
