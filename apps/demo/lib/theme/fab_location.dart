import 'package:material_ui/material_ui.dart';

/// FAB 位置：iOS 26 的悬浮底栏上方偏移。
///
/// Scaffold 自带的 FAB 位置会把按钮塞进底栏胶囊背后 —— 底栏是浮在内容之上
/// 的，FAB 得让开。非 iOS 26 主题（底栏不悬浮）用默认位置即可。
class AboveFloatingTabBarFabLocation extends FloatingActionButtonLocation {
  const AboveFloatingTabBarFabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final base = FloatingActionButtonLocation.endFloat.getOffset(
      scaffoldGeometry,
    );
    return Offset(base.dx, base.dy - 76);
  }
}
