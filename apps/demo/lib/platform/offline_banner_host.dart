import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'connectivity_monitor.dart';

/// 把断网提示条叠在整个应用最上面（不影响页面布局、不拦截点击）。
///
/// 只读 [ConnectivityMonitor.offline]：无网时显示顶部细条，联网后监控器
/// 通知重建，`OfflineBanner` 自动收起。所有本地功能始终可操作（本地优先）。
class OfflineBannerHost extends StatelessWidget {
  const OfflineBannerHost({
    super.key,
    required this.monitor,
    required this.child,
  });

  final ConnectivityMonitor monitor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ListenableBuilder(
            listenable: monitor,
            builder: (context, _) => OfflineBanner(offline: monitor.offline),
          ),
        ),
      ],
    );
  }
}
