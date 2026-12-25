import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';

/// 目录里的一个分组：标题 + 一张卡。
class GallerySection extends StatelessWidget {
  const GallerySection({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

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
                tokens.themeStyle == ThemeStyle.ios26 ? 20 : 4,
                tokens.themeStyle == ThemeStyle.ios26 ? 10 : 8,
                4,
                8,
              ),
            ),
            child: Text(
              title,
              style: tokens.themeStyle == ThemeStyle.ios26
                  ? tokens.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: tokens.isDark
                          ? const Color(0xFF9E9EA4)
                          : const Color(0xFF6C6C70),
                    )
                  : tokens.textTheme.labelLarge?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          AppCard(
            child: SizedBox(width: double.infinity, child: child),
          ),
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
