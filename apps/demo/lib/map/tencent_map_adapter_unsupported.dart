import 'package:material_ui/material_ui.dart';

import 'map_model.dart';
import 'tencent_map_config.dart';

/// Web / 不支持平台上的空实现 —— 签名与 native 版本保持一致，供 [map_page.dart] 统一调用。
Future<void> initializeTencentMapSdk({required bool privacyAgreed}) async {}

class NativeTencentMapView extends StatefulWidget {
  const NativeTencentMapView({
    super.key,
    required this.config,
    required this.points,
    required this.initialCenter,
    required this.satellite,
    required this.onControllerReady,
    this.onMapLoaded,
    this.onPointTap,
  });

  final TencentMapConfig config;
  final List<MapPoint> points;
  final MapPoint initialCenter;
  final bool satellite;
  final void Function(MapCameraController controller) onControllerReady;
  final VoidCallback? onMapLoaded;
  final void Function(MapPoint point)? onPointTap;

  @override
  State<NativeTencentMapView> createState() => _NativeTencentMapViewState();
}

class _NativeTencentMapViewState extends State<NativeTencentMapView> {
  @override
  Widget build(BuildContext context) => const Center(
        child: Text('当前平台不支持原生地图（仅 Android / iOS）'),
      );
}
