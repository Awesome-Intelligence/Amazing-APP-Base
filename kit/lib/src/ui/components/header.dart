import 'kit_header.dart';

/// 兼容旧入口：`Header` 即统一页头 [KitHeader]（字段 / 默认行为完全一致）。
///
/// 新代码请直接使用 [KitHeader] + `KitHeaderScaffold`；
/// 既有调用方（含下游 app）无需改动即可继续编译与运行。
class Header extends KitHeader {
  const Header({
    super.key,
    required super.title,
    super.leading1,
    super.leading2,
    super.titleIcon,
    super.action1,
    super.action2,
    super.menu,
    super.onTitleClick,
    super.maxChars,
    super.prominentLabel,
    super.onProminentTap,
    super.prominentLoading,
    super.glassBackdrop,
    super.largeTitle,
    super.automaticallyImplyLeading,
  });
}
