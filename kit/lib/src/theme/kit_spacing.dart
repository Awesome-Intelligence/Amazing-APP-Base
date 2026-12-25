/// 间距轴：密度系数 + 五档语义槽位。
///
/// 为什么要有这一轴：不同风格不该只差颜色和字号 —— 瑞士是**紧网格**、
/// 电子纸要**更大留白**（触控目标跟着变大）。间距要是写死在组件里，
/// 换主题时节奏不变，看起来就还是「同一套界面换了皮」。
///
/// 两种用法：
/// - 新代码按语义取槽位：`KitTheme.of(context).spacing.md`；
/// - 已有代码按密度换算：`themedSpace(context, 16)` / `themedInsets(context, padding)`。
///
/// 组件里**别再写死** `EdgeInsets.all(16)` / `SizedBox(height: 12)` ——
/// 写死就跟主题脱钩，换风格时那几处不变，整屏节奏还是老样子。
///
/// 槽位给的是**绝对值**（不乘密度），密度只作用于 [of] —— 这样
/// 「按语义取值」和「按密度换算」两条路不会互相叠乘。
class KitSpacing {
  const KitSpacing({
    this.density = 1,
    this.xs = 4,
    this.sm = 8,
    this.md = 12,
    this.lg = 16,
    this.xl = 24,
  });

  /// 密度系数：把组件里的数值乘以它。`1` = 不动。
  final double density;

  /// 极小间隙（图标与文字之间那种）。
  final double xs;

  /// 行内元素之间。
  final double sm;

  /// 块内元素之间。
  final double md;

  /// 卡片内边距 / 列表行的左右留白。
  final double lg;

  /// 分区之间。
  final double xl;

  /// 把任意数值按密度换算 —— `themedSpace` / `themedInsets` 走这里。
  double of(double value) => value * density;

  /// M3 默认节奏。
  static const KitSpacing m3 = KitSpacing();

  /// 瑞士：紧网格，间距收到 3/4（16 → 12、8 → 6）。
  static const KitSpacing swiss = KitSpacing(
    density: 0.75,
    xs: 3,
    sm: 6,
    md: 9,
    lg: 12,
    xl: 18,
  );

  /// 电子纸：留白放大到 5/4（16 → 20、8 → 10），触控目标跟着变大。
  static const KitSpacing eInk = KitSpacing(
    density: 1.25,
    xs: 5,
    sm: 10,
    md: 15,
    lg: 20,
    xl: 30,
  );

  /// iOS 26：HIG 标准节奏 —— 页面左右留白 16、最小触控目标 44、分区间隔 24。
  static const KitSpacing ios26 = KitSpacing(
    density: 1,
    xs: 4,
    sm: 8,
    md: 12,
    lg: 16,
    xl: 24,
  );

  @override
  bool operator ==(Object other) =>
      other is KitSpacing &&
      other.density == density &&
      other.xs == xs &&
      other.sm == sm &&
      other.md == md &&
      other.lg == lg &&
      other.xl == xl;

  @override
  int get hashCode => Object.hash(density, xs, sm, md, lg, xl);
}
