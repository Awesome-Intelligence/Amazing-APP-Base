import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_tokens.dart';

/// 品牌页脚 —— 设置页底部「关于」区：App 信息 + 公司品牌标识。
///
/// 默认展示 Awesome Intelligence 公司 logo（随 kit 打包的透明底 PNG，
/// 放在白底圆角衬底里，深浅模式都保持可读，版式对齐 Trace iOS 设置页「关于」）。
/// 下游想只留文字字标时传 `showBrandLogo: false`，按 [brandName] 渲染原生文字。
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
    this.showBrandLogo = true,
    this.websiteUrl = defaultWebsiteUrl,
    this.onOpenWebsite,
  });

  /// 公司字标默认文案（也是 [showBrandLogo] 关闭时的文字字标）。
  static const String defaultBrandName = 'Awesome Intelligence';

  /// 公司官网默认地址。
  static const String defaultWebsiteUrl = 'https://awesomeintelligence.top';

  /// 公司 logo 浅色版资产（黑字，配白底/浅色衬底）。
  static const String brandLogoAsset =
      'assets/brand/AwesomeIntelligenceLogo-light.png';

  /// 公司 logo 深色版资产（白字，配深色衬底，供下游单独复用）。
  static const String brandLogoDarkAsset =
      'assets/brand/AwesomeIntelligenceLogo-dark.png';

  /// kit 的包名：`Image.asset` 从依赖包里取资产要带 `package`。
  static const String brandLogoPackage = 'kit';

  /// 页脚里公司 logo 的显示高度（原图 1064×355，宽度按比例约 132）。
  static const double brandLogoHeight = 44;

  /// App 名称（可选）。
  final String? appName;

  /// App logo（可选）；传任意 Widget，组件会限制在 64×64 内。
  final Widget? appLogo;

  /// 版本号字符串（显示为「版本 x」；空字符串不显示这一行）。
  final String version;

  /// 公司字标文案（公司 logo 的无障碍标签 [showBrandLogo] 关闭时的文字字标）。
  final String brandName;

  /// 是否展示公司 logo。默认 true；false 时只留 [brandName] 文字字标
  /// （下游换成自有品牌或只要文字版时用）。
  final bool showBrandLogo;

  /// 点击品牌标识时传给回调的官网 URL。
  final String websiteUrl;

  /// 打开官网的回调（入参是 [websiteUrl]）。平台跳转由 app 层实现。
  final Future<void> Function(String url)? onOpenWebsite;

  TextStyle? _textMarkStyle(ThemeTokens tokens) =>
      tokens.textTheme.titleSmall?.copyWith(
        color: Colors.black,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      );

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

    final textMark = Text(
      brandName,
      textAlign: TextAlign.center,
      style: _textMarkStyle(tokens),
    );

    final brandMarkContent = showBrandLogo
        ? Image.asset(
            brandLogoAsset,
            package: brandLogoPackage,
            height: brandLogoHeight,
            fit: BoxFit.contain,
            // 装饰图：品牌名由外层 Semantics 统一朗读，避免读两遍。
            excludeFromSemantics: true,
            // 资产缺失（例如下游裁剪打包资源配置）时退回文字，不显示破图。
            errorBuilder: (context, error, stackTrace) => textMark,
          )
        : textMark;

    final brandMark = Semantics(
      button: onOpenWebsite != null,
      label: onOpenWebsite == null
          ? brandName
          : strings.brandFooterOpenWebsite(brandName),
      excludeSemantics: true,
      child: Material(
        // 品牌标识固定白底衬垫：公司 logo 浅色版是黑字，深色模式下也保持可读
        // （不跟主题反色，与 Trace iOS 一致）。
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
              showBrandLogo
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                  : const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: brandMarkContent,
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
