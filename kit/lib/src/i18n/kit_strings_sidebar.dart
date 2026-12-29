import 'kit_strings.dart';

/// 侧边栏（Trace 形态）新增的通用文案：入口按钮、底部栏槽位。
///
/// 与 [KitStringsExtra] 一样走扩展，避免撑大 `kit_strings.dart` 基线文件。
extension KitStringsSidebar on KitStrings {
  /// 页头侧边栏入口按钮的无障碍标签 / 悬停提示。
  String get navSidebar {
    if (identical(this, KitStrings.traditionalChinese)) return '側邊欄';
    if (identical(this, KitStrings.english)) return 'Sidebar';
    if (identical(this, KitStrings.japanese)) return 'サイドバー';
    return '侧边栏';
  }

  /// 侧边栏底部栏右侧「新建」圆钮的标签（下游可覆盖为业务动作名）。
  String get sidebarNew {
    if (identical(this, KitStrings.traditionalChinese)) return '新增';
    if (identical(this, KitStrings.english)) return 'New';
    if (identical(this, KitStrings.japanese)) return '新規';
    return '新建';
  }
}
