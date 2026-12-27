import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_tencent_map/flutter_tencent_map.dart';
import 'package:material_ui/material_ui.dart';

import 'map_model.dart';
import 'tencent_map_config.dart';

/// 初始化腾讯地图 SDK。
///
/// 工信部合规要求：用户同意隐私协议之前不得初始化涉及隐私的 SDK，所以这里
/// 必须由调用方显式传入 [privacyAgreed]，顺序是 setAgreePrivacy → start。
Future<void> initializeTencentMapSdk({required bool privacyAgreed}) async {
  if (!TencentMapConfig.isNativePlatform) return;
  await TencentMapInitializer.setAgreePrivacy(privacyAgreed);
  await TencentMapInitializer.start();
}

/// 声明式腾讯地图视图：覆盖物用 Set diff 同步，相机交给 Controller。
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
  Set<Marker> _markers() => {
        for (final p in widget.points)
          Marker(
            id: p.id,
            position: LatLng(p.latitude, p.longitude),
            infoWindow: InfoWindow(title: p.title, snippet: p.snippet),
            onTap: () => widget.onPointTap?.call(p),
          ),
      };

  @override
  Widget build(BuildContext context) {
    // 桌面端编进了这份代码，但插件没有桌面实现，不能创建 PlatformView。
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return const Center(
        child: Text('当前平台不支持原生地图（仅 Android / iOS）'),
      );
    }

    return TencentMap(
      apiKey: TencentMapApiKey(
        androidKey:
            widget.config.androidKey.isEmpty ? null : widget.config.androidKey,
        iosKey: widget.config.iosKey.isEmpty ? null : widget.config.iosKey,
      ),
      initialCameraPosition: CameraPosition(
        target: LatLng(
          widget.initialCenter.latitude,
          widget.initialCenter.longitude,
        ),
        zoom: 13,
      ),
      mapType: widget.satellite ? MapType.satellite : MapType.normal,
      compassEnabled: true,
      scaleEnabled: true,
      markers: _markers(),
      onMapCreated: (controller) =>
          widget.onControllerReady(_NativeMapCameraController(controller)),
      onMapLoaded: widget.onMapLoaded,
    );
  }
}

class _NativeMapCameraController implements MapCameraController {
  _NativeMapCameraController(this._controller);

  final TencentMapController _controller;

  @override
  Future<void> zoomIn() => _controller.moveCamera(CameraUpdate.zoomIn());

  @override
  Future<void> zoomOut() => _controller.moveCamera(CameraUpdate.zoomOut());

  @override
  Future<void> focusOn(MapPoint point) => _controller.moveCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(point.latitude, point.longitude),
          15,
        ),
      );
}
