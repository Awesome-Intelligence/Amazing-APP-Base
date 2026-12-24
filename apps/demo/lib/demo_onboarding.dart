import 'package:material_ui/material_ui.dart';
import 'package:kit/kit_ui.dart';

/// demo 的欢迎页内容 —— 仿 iOS 提醒事项首次打开那张：
/// 一句大标题 + 四条「图标组 / 粗体标题 / 灰色说明」+ 底部「继续」。
///
/// 图标和颜色属于**内容**，由 app 给；底座只管排版、弹起和写盘。
/// 业务 app 照这个文件改文字/图标/颜色/条数即可。
const demoFeatureTitle = '欢迎使用待办助手';

/// 标题上方的 App 图标，仿 iOS「密码」App 那张：黑圆角方块 + 三把彩色钥匙。
/// 真 app 换成自己的启动图即可（传任意 Widget）；不想要就别传 appIcon。
final Widget demoFeatureAppIcon = Center(
  child: Container(
    width: 84,
    height: 84,
    decoration: BoxDecoration(
      color: const Color(0xFF1C1C1E),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(left: 18, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFFFFD60A))),
        Positioned(left: 28, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFF30D158))),
        Positioned(left: 38, child: Icon(Icons.key_rounded, size: 52, color: Color(0xFF0A84FF))),
      ],
    ),
  ),
);

final List<FeatureIntroItem> demoFeatureItems = [
  const FeatureIntroItem(
    icons: [
      Icons.checklist_rounded,
      Icons.edit_note_rounded,
      Icons.flag_rounded,
      Icons.flag_rounded,
    ],
    title: '快速创建待办',
    description: '在列表里说一句话、问问助手，或把网页链接丢进来，都能记成待办。',
    tintColor: Color(0xFF34C759), // iOS system green
  ),
  const FeatureIntroItem(
    icons: [Icons.shopping_cart_rounded],
    title: '日常采购',
    description: '添加的东西会自动按类别整理，采购清单不用自己归类。',
    tintColor: Color(0xFFFF9500), // iOS system orange
  ),
  const FeatureIntroItem(
    icons: [Icons.people_rounded, Icons.person_add_rounded],
    title: '轻松共享',
    description: '把清单分享给家人或同事，还能把任务指派给具体的人。',
    tintColor: Color(0xFFFFCC00), // iOS system yellow
  ),
  const FeatureIntroItem(
    icons: [
      Icons.grid_view_rounded,
      Icons.label_rounded,
      Icons.auto_awesome_rounded,
      Icons.inventory_2_rounded,
    ],
    title: '强大的整理功能',
    description: '用标签分类、智能列表归集，让每个项目该做的事一目了然。',
    tintColor: Color(0xFF007AFF), // iOS system blue
  ),
];
