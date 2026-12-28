import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_theme.dart';

/// 品牌页脚 —— 设置页底部「关于」区：App 信息 + 公司字标。
///
/// 字标用原生文字排版（白底圆角垫，深浅模式都保持黑字白底可读），
/// 不引图片资产 —— iOS / Android 两端形态一致。
///
/// 官网跳转属于平台能力，底座不引 url_launcher：[onOpenWebsite] 由 app 注入
/// （demo 用已有 url_launcher 实现）；不传则只展示、不响应点击。
class BrandFooter extends StatelessWidget {
  const BrandFooter({
    super.key,
    this.appName,
    this.appLogo,
    this.version = '',
    this.brandName = defaultBrandName,
    this.websiteUrl = defaultWebsiteUrl,
    this.onOpenWebsite,
  });

  /// 公司字标默认文案。
  static const String defaultBrandName = 'Awesome Intelligence';

  /// 公司官网默认地址。
  static const String defaultWebsiteUrl = 'https://awesomeintelligence.top';

  /// App 名称（可选）。
  final String? appName;

  /// App logo（可选）；传任意 Widget，组件会限制在 64×64 内。
  final Widget? appLogo;

  /// 版本号字符串（显示为「版本 x」；空字符串不显示这一行）。
  final String version;

  /// 公司字标文案。
  final String brandName;

  /// 点击字标时传给回调的官网 URL。
  final String websiteUrl;

  /// 打开官网的回调（入参是 [websiteUrl]）。平台跳转由 app 层实现。
  final Future<void> Function(String url)? onOpenWebsite;

  @override
  Widget build(BuildContext context) {
    if (!KitTheme.optionsOf(context).brandFooter) {
      return const SizedBox.shrink();
    }
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final name = appName?.trim() ?? '';
    final versionText = version.trim();
    final hasAppInfo =
        appLogo != null || name.isNotEmpty || versionText.isNotEmpty;

    final brandMark = Semantics(
      button: onOpenWebsite != null,
      label: onOpenWebsite == null
          ? brandName
          : strings.brandFooterOpenWebsite(brandName),
      excludeSemantics: true,
      child: Material(
        // 品牌字标固定黑字白底：深色模式下也保持同样可读（不跟主题反色）。
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: tokens.shapes.small,
          side: BorderSide(color: Colors.black.withValues(alpha: 0.10)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpenWebsite == null
              ? null
              : () => onOpenWebsite!(websiteUrl),
          highlightColor: Colors.black.withValues(alpha: 0.06),
          splashColor: Colors.transparent,
          child: Padding(
            padding: themedInsets(
              context,
              const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: Text(
              brandName,
              textAlign: TextAlign.center,
              style: tokens.textTheme.titleSmall?.copyWith(
                color: Colors.black,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasAppInfo) ...[
            if (appLogo != null) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 64, maxHeight: 64),
                child: appLogo,
              ),
              SizedBox(height: themedSpace(context, 10)),
            ],
            if (name.isNotEmpty)
              Text(
                name,
                textAlign: TextAlign.center,
                style: tokens.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (versionText.isNotEmpty) ...[
              SizedBox(height: themedSpace(context, 2)),
              Text(
                strings.brandFooterVersion(versionText),
                textAlign: TextAlign.center,
                style: tokens.textTheme.bodySmall?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            SizedBox(height: themedSpace(context, 16)),
          ],
          brandMark,
        ],
      ),
    );
  }
}
