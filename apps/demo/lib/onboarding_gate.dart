import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

/// 功能介绍闸门 —— 启动时判断要不要弹半屏 sheet（app 层接线，不是 kit 的一部分）。
///
/// 跟旧版全屏 `OnboardingGate` 的关键差别：这里**不替换 child**。
/// sheet 的语义就是「主界面已经在那儿，顺带介绍几个点」，所以 child 从第一帧
/// 就渲染；读完盘发现没看过，再在它上面弹 `FeatureIntroSheet`。
///
/// 流程：
/// 1. 先渲染 [child]（主界面可见）；同时读 [store] 的完成状态
/// 2. 没看过就弹 sheet；看过就什么都不做
/// 3. sheet 关闭（点按钮 / 下滑 / 点遮罩）后统一写盘 —— 下滑也算「看过」
///
/// 用一个 [bool] 标记防重入：build 可能被多次调用（主题切换等），但 sheet 只弹一次。
/// [version] 传 app 版本；大版本更新后想再介绍一次，换版本号即可。
/// [store] 可注入，测试塞一个假的就能验证「看过就不弹」。
class OnboardingGate extends StatefulWidget {
  const OnboardingGate({
    super.key,
    required this.store,
    required this.child,
    required this.title,
    required this.items,
    this.appIcon,
    this.version = '',
    this.checkOnStart = true,
  });

  final OnboardingStore store;
  final Widget child;

  /// sheet 的内容：可选 App 图标 + 一句大标题 + 若干条功能介绍。由业务给，底座不猜。
  final Widget? appIcon;
  final String title;
  final List<FeatureIntroItem> items;

  /// 当前版本号。空串 = 看过一次就永久完成。
  final String version;

  /// 关掉自动检查（单测里单独测 UI 时用）。
  final bool checkOnStart;

  @override
  State<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<OnboardingGate> {
  /// 防止 build 多次触发时重复弹 sheet。
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (widget.checkOnStart) _decide();
  }

  /// 设置页「重新查看」可以强制重放 —— 由外部 reset() 后重建本闸门即可。
  Future<void> _decide() async {
    final state = await widget.store.load();
    if (!mounted || state.isCompleted(widget.version)) return;
    // 等这一帧 build 完、主界面已经挂上树，再弹 sheet。
    WidgetsBinding.instance.addPostFrameCallback((_) => _show());
  }

  Future<void> _show() async {
    if (!mounted || _shown) return;
    _shown = true;
    // 按钮 / 下滑 / 点遮罩都会关闭 sheet，future 完成即走到下面那行。
    // 不必给 onDone 传业务回调 —— 写盘只有这一处，避免两条路径各写一遍。
    await FeatureIntroSheet.show(
      context,
      title: widget.title,
      items: widget.items,
      appIcon: widget.appIcon,
    );
    await widget.store.complete(widget.version);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
