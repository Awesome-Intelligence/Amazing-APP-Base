import 'dart:async';

import 'package:kit/kit_ui.dart' show KitTheme;
import 'package:material_ui/material_ui.dart';

import 'map_model.dart';
import 'tencent_map_adapter.dart';
import 'tencent_map_config.dart';

/// 腾讯地图集成示例页。
///
/// 三段降级保证任何平台 / 任何配置下都不会白屏：
/// 不支持的平台 → Key 未注入 → 隐私同意 → 原生地图。
/// 隐私同意前不调用任何 SDK 初始化，符合国内上架合规要求。
class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    this.config = const TencentMapConfig(),
    this.points = kDemoMapPoints,
    this.initialCenter = kMapDefaultCenter,
  });

  final TencentMapConfig config;
  final List<MapPoint> points;
  final MapPoint initialCenter;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  bool _privacyAgreed = false;
  bool _initializing = false;
  String? _initError;
  bool _satellite = false;
  String? _selectedId;
  MapCameraController? _controller;

  Future<void> _agreeAndInitialize() async {
    setState(() {
      _initializing = true;
      _initError = null;
    });
    try {
      await initializeTencentMapSdk(privacyAgreed: true);
      if (!mounted) return;
      setState(() {
        _privacyAgreed = true;
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = '$e';
        _initializing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('地图')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!TencentMapConfig.isNativePlatform) {
      return const _InfoCard(
        title: '当前平台暂不支持地图',
        body: '腾讯地图官方 Flutter 插件仅实装 Android / iOS。\n'
            '请在移动设备运行，以查看底图、覆盖物与相机交互。',
      );
    }
    if (!widget.config.hasKey) {
      return const _InfoCard(
        title: '尚未配置腾讯位置服务 Key',
        body: '1. 前往 https://lbs.qq.com/ 创建应用，获取 Android / iOS Key 并绑定包名。\n'
            '2. 运行时注入 Key（不要写进仓库）：\n'
            '   flutter run -d android '
            '--dart-define=TENCENT_MAP_ANDROID_KEY=你的_android_key '
            '--dart-define=TENCENT_MAP_IOS_KEY=你的_ios_key',
      );
    }
    if (_initError != null) {
      return _InfoCard(
        title: '地图初始化失败',
        body: _initError!,
        action: '重试',
        onAction: _agreeAndInitialize,
      );
    }
    if (!_privacyAgreed) {
      return _InfoCard(
        title: '使用地图前需要你的同意',
        body: '地图 SDK 联网加载底图瓦片，用于展示位置与地图能力。\n'
            '按国内隐私合规要求，需先同意隐私政策才会初始化地图 SDK。',
        action: _initializing ? '初始化中…' : '同意并加载地图',
        onAction: _initializing ? null : _agreeAndInitialize,
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: NativeTencentMapView(
            config: widget.config,
            points: widget.points,
            initialCenter: widget.initialCenter,
            satellite: _satellite,
            onControllerReady: (controller) => _controller = controller,
            onPointTap: (point) =>
                setState(() => _selectedId = point.id),
          ),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'map_zoom_in',
                tooltip: '放大',
                onPressed: () => unawaited(_controller?.zoomIn()),
                child: const Icon(Icons.add),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_zoom_out',
                tooltip: '缩小',
                onPressed: () => unawaited(_controller?.zoomOut()),
                child: const Icon(Icons.remove),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'map_recenter',
                tooltip: '回到默认位置',
                onPressed: () =>
                    unawaited(_controller?.focusOn(widget.initialCenter)),
                child: const Icon(Icons.my_location_outlined),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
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
                  label: Text(point.title),
                  selected: _selectedId == point.id,
                  onSelected: (_) {
                    setState(() => _selectedId = point.id);
                    unawaited(_controller?.focusOn(point));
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
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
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
                  FilledButton(onPressed: onAction, child: Text(action!)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
