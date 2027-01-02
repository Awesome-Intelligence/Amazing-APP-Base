import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:kit/kit_ui.dart'
    show AppCard, KitHeader, KitHeaderScaffold, KitTheme, PrimaryButton;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'map_model.dart';

const _osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _esriImageryTileUrl =
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

/// 地图集成示例页。
///
/// 纯 Flutter 底图（flutter_map + OpenStreetMap 瓦片），无需 Key 与原生 SDK，
/// Android / iOS / Web / 桌面都能渲染；进入页面前先征求联网加载瓦片的同意。
class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    this.points = kDemoMapPoints,
    this.initialCenter = kMapDefaultCenter,
    this.tileProvider,
  });

  final List<MapPoint> points;
  final MapPoint initialCenter;

  /// 测试里注入内存瓦片，避免 widget test 真的去拉网络图片。
  final TileProvider? tileProvider;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool _privacyAgreed = false;
  bool _satellite = false;
  String? _selectedId;
  final MapController _mapController = MapController();
  MapCameraController? _camera;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _agree() {
    setState(() => _privacyAgreed = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: KitHeaderScaffold(
        header: const KitHeader(title: '地图'),
        bodyBuilder: (context) =>
            _privacyAgreed ? _buildMap(context) : _buildConsent(context),
      ),
    );
  }

  Widget _buildConsent(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: _InfoCard(
        title: '使用地图前需要你的同意',
        body:
            '地图底图来自 OpenStreetMap / Esri 的在线瓦片服务，加载地图会向'
            '瓦片服务器发送请求（包含网络地址与可视区域）。\n同意后才会开始加载。',
        action: '同意并加载地图',
        onAction: _agree,
      ),
    );
  }

  Widget _buildMap(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _latLng(widget.initialCenter),
              initialZoom: 13,
              minZoom: 3,
              maxZoom: 19,
              onMapReady: () =>
                  _camera = _FlutterMapCameraController(_mapController),
              onTap: (_, _) => setState(() => _selectedId = null),
            ),
            children: [
              TileLayer(
                urlTemplate: _satellite ? _esriImageryTileUrl : _osmTileUrl,
                userAgentPackageName: 'com.awesomeintelligence.basekit',
                tileProvider: widget.tileProvider,
              ),
              MarkerLayer(
                markers: [
                  for (final p in widget.points)
                    Marker(
                      point: _latLng(p),
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedId = p.id),
                        child: Icon(
                          Icons.location_on,
                          size: 40,
                          color: _selectedId == p.id
                              ? colorScheme.primary
                              : colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              SimpleAttributionLayer(
                alignment: Alignment.topLeft,
                builder: (context) => Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: 8,
                    top: MediaQuery.paddingOf(context).top + 4,
                  ),
                  child: Text(
                    _satellite
                        ? '© Esri World Imagery'
                        : '© OpenStreetMap contributors',
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 12,
          top: MediaQuery.paddingOf(context).top + 12,
          child: Column(
            children: [
              FloatingActionButton.small(
                // ui:allow-raw: 地图页小号缩放/定位按钮沿用 M3 small FAB（KitFloatingActionButton 无 small 形态）
                heroTag: 'map_zoom_in',
                tooltip: '放大',
                onPressed: () => unawaited(_camera?.zoomIn()),
                child: const Icon(Icons.add),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                // ui:allow-raw: 地图页小号缩放/定位按钮沿用 M3 small FAB（KitFloatingActionButton 无 small 形态）
                heroTag: 'map_zoom_out',
                tooltip: '缩小',
                onPressed: () => unawaited(_camera?.zoomOut()),
                child: const Icon(Icons.remove),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                // ui:allow-raw: 地图页小号缩放/定位按钮沿用 M3 small FAB（KitFloatingActionButton 无 small 形态）
                heroTag: 'map_recenter',
                tooltip: '回到默认位置',
                onPressed: () =>
                    unawaited(_camera?.focusOn(widget.initialCenter)),
                child: const Icon(Icons.my_location_outlined),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                // ui:allow-raw: 地图页小号缩放/定位按钮沿用 M3 small FAB（KitFloatingActionButton 无 small 形态）
                heroTag: 'map_map_type',
                tooltip: _satellite ? '切回普通地图' : '切换卫星图',
                onPressed: () => setState(() => _satellite = !_satellite),
                child: Icon(
                  _satellite ? Icons.map_outlined : Icons.layers_outlined,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.points.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final point = widget.points[i];
                return ChoiceChip(
                  // ui:allow-raw: 地图页点位横向选择条用 ChoiceChip，与 flutter_map 示例布局绑定
                  label: Text(point.title),
                  selected: _selectedId == point.id,
                  onSelected: (_) {
                    setState(() => _selectedId = point.id);
                    unawaited(_camera?.focusOn(point));
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

LatLng _latLng(MapPoint point) => LatLng(point.latitude, point.longitude);

class _FlutterMapCameraController implements MapCameraController {
  _FlutterMapCameraController(this._controller);

  final MapController _controller;

  LatLng get _center => _controller.camera.center;

  double get _zoom => _controller.camera.zoom;

  @override
  Future<void> zoomIn() async {
    _controller.move(_center, (_zoom + 1).clamp(0, 19));
  }

  @override
  Future<void> zoomOut() async {
    _controller.move(_center, (_zoom - 1).clamp(0, 19));
  }

  @override
  Future<void> focusOn(MapPoint point) async {
    _controller.move(_latLng(point), 15);
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AppCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.map_outlined, color: tokens.colorScheme.primary),
              const SizedBox(height: 12),
              Text(title, style: tokens.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                body,
                style: tokens.textTheme.bodyMedium?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 20),
                PrimaryButton(text: action!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
