import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';

/// 目录里的一个分组：标题 + 一张卡。
class GallerySection extends StatelessWidget {
  const GallerySection({
    required this.title,
    required this.child,
    this.cardPadding,
    this.framed = true,
    super.key,
  });

  final String title;
  final Widget child;

  /// 传给外层 [AppCard] 的内边距；列表分组在 iOS 下可传 `EdgeInsets.zero` 避免双重留白。
  final EdgeInsetsGeometry? cardPadding;

  /// false 时不包外层卡片，让子组件本身作为独立分组卡呈现（如 StatsCard）。
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return Padding(
      padding: themedInsets(context, const EdgeInsets.only(bottom: 16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: themedInsets(
              context,
              EdgeInsets.fromLTRB(
                // iOS 26 分组小标题与 SettingsSectionHeader / FormSection 同一条
                // 28pt 对齐线（列表本身已有 16 左右边距，这里再缩进 12）。
                tokens.themeStyle == ThemeStyle.ios26 ? 12 : 4,
                tokens.themeStyle == ThemeStyle.ios26 ? 10 : 8,
                tokens.themeStyle == ThemeStyle.ios26 ? 12 : 4,
                8,
              ),
            ),
            child: Text(
              title,
              style: tokens.themeStyle == ThemeStyle.ios26
                  ? tokens.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w400,
                      ),
                      // 走语义 token（secondaryLabel），不写死系统灰（HIG Color）。
                      color: tokens.colorScheme.onSurfaceVariant,
                    )
                  : tokens.textTheme.labelLarge?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          if (framed)
            AppCard(
              padding: cardPadding ?? const EdgeInsets.all(16),
              child: SizedBox(width: double.infinity, child: child),
            )
          else
            SizedBox(width: double.infinity, child: child),
        ],
      ),
    );
  }
}

/// 反馈与进度分组：自带进度与遮罩状态，从目录页拆出以控制单文件行数。
class GalleryFeedbackSection extends StatefulWidget {
  const GalleryFeedbackSection({super.key});

  @override
  State<GalleryFeedbackSection> createState() => _GalleryFeedbackSectionState();
}

class _GalleryFeedbackSectionState extends State<GalleryFeedbackSection> {
  double _progress = 0.35;
  bool _loading = false;

  void _toast(String text, [NoticeSeverity severity = NoticeSeverity.info]) =>
      showAppNotice(context, message: text, severity: severity);

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return GallerySection(
      title: '反馈与进度',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppNotice(message: '保存成功', severity: NoticeSeverity.success),
          SizedBox(height: themedSpace(context, 8)),
          const AppNotice(message: '保存失败', severity: NoticeSeverity.error),
          SizedBox(height: themedSpace(context, 8)),
          const AppNotice(
            message: '网络不稳，稍后重试',
            severity: NoticeSeverity.warning,
          ),
          SizedBox(height: themedSpace(context, 8)),
          const AppNotice(message: '已切换到离线模式', severity: NoticeSeverity.info),
          SizedBox(height: themedSpace(context, 16)),
          LinearProgressBar(progress: _progress),
          SizedBox(height: themedSpace(context, 8)),
          Row(
            children: [
              SecondaryButton(
                text: '进度 +0.2',
                onPressed: () => setState(
                  () => _progress = (_progress + 0.2).clamp(0.0, 1.0),
                ),
              ),
              SizedBox(width: themedSpace(context, 12)),
              Text(
                '${(_progress * 100).round()}%',
                style: tokens.textTheme.bodyMedium,
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 16)),
          Row(
            children: [
              CircularProgressIndicatorWithText(progress: _progress),
              SizedBox(width: themedSpace(context, 24)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusMark(filled: true),
                      SizedBox(width: themedSpace(context, 8)),
                      Text('已开始'),
                    ],
                  ),
                  SizedBox(height: themedSpace(context, 8)),
                  Row(
                    children: [
                      StatusMark(filled: false),
                      SizedBox(width: themedSpace(context, 8)),
                      Text('未开始'),
                    ],
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 16)),
          SizedBox(
            height: 120,
            child: LoadingOverlay(
              isLoading: _loading,
              child: Center(
                child: SecondaryButton(
                  text: _loading ? '加载中…' : '点我看遮罩',
                  onPressed: () {
                    setState(() => _loading = true);
                    Future<void>.delayed(const Duration(milliseconds: 800), () {
                      if (mounted) {
                        setState(() => _loading = false);
                      }
                      _toast('加载完成', NoticeSeverity.success);
                    });
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
