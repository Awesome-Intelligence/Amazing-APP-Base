import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import '../demo_store.dart';

/// 主题选项页 —— 演示底座 `ThemeOptions` 每个开关的实时效果。
///
/// 开关只改 [DemoStore.themeOptions]（运行时预览，不落盘）：整个应用外壳的
/// `Ios26AppShell` 会拿到新配置重建，本页与所有页面立刻按新配置重绘。
/// 真正的 app 应在入口声明一份 `const ThemeOptions(...)`，不需要这页。
class ThemeOptionsPage extends StatefulWidget {
  const ThemeOptionsPage({
    super.key,
    required this.store,
    required this.onBackClick,
  });

  final DemoStore store;
  final VoidCallback onBackClick;

  /// 演示用强调色（深青绿，浅底白字对比度足够）。
  static const Color demoAccent = Color(0xFF00695C);

  @override
  State<ThemeOptionsPage> createState() => _ThemeOptionsPageState();
}

class _ThemeOptionsPageState extends State<ThemeOptionsPage> {
  bool _scrolled = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical) {
      final next = notification.metrics.pixels > 16;
      if (next != _scrolled) setState(() => _scrolled = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) => _buildPage(context, widget.store.themeOptions),
    );
  }

  Widget _buildPage(BuildContext context, ui.ThemeOptions options) {
    final tokens = ui.KitTheme.of(context);
    final strings = ui.KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    void set(ui.ThemeOptions next) => widget.store.updateThemeOptions(next);

    void toggleStyle(ThemeStyle style, bool enabled) {
      final next = {...options.themeStyles};
      if (enabled) {
        next.add(style);
      } else {
        if (next.length <= 1) {
          ui.showAppNotice(
            context,
            message: strings.themeOptionsKeepOneStyle,
            severity: ui.NoticeSeverity.warning,
          );
          return;
        }
        next.remove(style);
      }
      set(options.copyWith(themeStyles: next));
    }

    final header = ui.Header(
      title: ios26
          ? (_scrolled ? strings.themeOptionsSection : '')
          : strings.themeOptionsSection,
      leading1: IconButton(
        onPressed: widget.onBackClick,
        icon: Icon(ui.themedIcon(context, Icons.arrow_back)),
        tooltip: strings.back,
      ),
      glassBackdrop: ios26 && _scrolled,
    );

    final listView = ListView(
      padding: ui.themedInsets(
        context,
        EdgeInsets.only(
          top: ios26 ? MediaQuery.paddingOf(context).top + 56 + 4 : 0,
          bottom: ios26 ? MediaQuery.paddingOf(context).bottom + 32 : 24,
        ),
      ),
      children: [
        if (ios26)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: Text(
              strings.themeOptionsSection,
              style: tokens.textTheme.displayLarge,
            ),
          ),
        ui.SettingsSectionHeader(title: strings.themeOptionsPreviewTitle),
        ui.SettingsCard(
          children: [
            Padding(
              padding: ui.themedInsets(context, const EdgeInsets.all(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.themeOptionsPreviewBody,
                    style: tokens.textTheme.bodySmall?.copyWith(
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ui.PrimaryButton(
                        text: strings.themeOptionsPreviewPrimary,
                        onPressed: () {},
                      ),
                      ui.SecondaryButton(
                        text: strings.themeOptionsPreviewSecondary,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ui.LiquidGlass(
                    borderRadius: ui.themedPill(context),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Text(
                      strings.themeOptionsPreviewGlass,
                      style: tokens.textTheme.labelLarge?.copyWith(
                        color: tokens.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsStylesSection),
        ui.SettingsCard(
          children: [
            for (final style in ThemeStyle.values)
              ui.ToggleRow(
                icon: switch (style) {
                  ThemeStyle.swiss => Icons.grid_view_outlined,
                  ThemeStyle.eInk => Icons.menu_book_outlined,
                  ThemeStyle.ios26 => Icons.blur_on_outlined,
                },
                title: strings.themeStyleName(style),
                subtitle: strings.themeOptionsStyleSubtitle(style),
                isChecked: options.themeStyles.contains(style),
                onCheckedChange: (v) => toggleStyle(style, v),
              ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsIosPaletteSection),
        ui.SettingsCard(
          children: [
            ui.ToggleRow(
              icon: Icons.contrast,
              title: strings.themeOptionsIosPaletteTitle,
              subtitle: strings.themeOptionsIosPaletteDesc,
              isChecked: options.iosPalette == ui.IosPalette.mono,
              onCheckedChange: (v) => set(
                options.copyWith(
                  iosPalette: v ? ui.IosPalette.mono : ui.IosPalette.system,
                ),
              ),
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsMaterialsSection),
        ui.SettingsCard(
          children: [
            ui.ToggleRow(
              icon: Icons.layers_outlined,
              title: strings.themeOptionsGlassEffectsTitle,
              subtitle: strings.themeOptionsGlassEffectsDesc,
              isChecked: options.glassEffects,
              onCheckedChange: (v) => set(options.copyWith(glassEffects: v)),
            ),
            ui.ToggleRow(
              icon: Icons.wallpaper_outlined,
              title: strings.themeOptionsGlassBackdropTitle,
              subtitle: strings.themeOptionsGlassBackdropDesc,
              isChecked: options.glassBackdrop,
              onCheckedChange: (v) => set(options.copyWith(glassBackdrop: v)),
            ),
            ui.ToggleRow(
              icon: Icons.grain,
              title: strings.themeOptionsPaperTextureTitle,
              subtitle: strings.themeOptionsPaperTextureDesc,
              isChecked: options.paperTexture,
              onCheckedChange: (v) => set(options.copyWith(paperTexture: v)),
            ),
            ui.ToggleRow(
              icon: Icons.emoji_symbols,
              title: strings.themeOptionsSfSymbolsTitle,
              subtitle: strings.themeOptionsSfSymbolsDesc,
              isChecked: options.sfSymbols,
              onCheckedChange: (v) => set(options.copyWith(sfSymbols: v)),
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsBehaviorSection),
        ui.SettingsCard(
          children: [
            ui.ToggleRow(
              icon: Icons.dark_mode_outlined,
              title: strings.themeOptionsDarkModeTitle,
              subtitle: strings.themeOptionsDarkModeDesc,
              isChecked: options.darkMode,
              onCheckedChange: (v) => set(options.copyWith(darkMode: v)),
            ),
            ui.ToggleRow(
              icon: Icons.palette_outlined,
              title: strings.themeOptionsAccentColorTitle,
              subtitle: strings.themeOptionsAccentColorDesc,
              isChecked:
                  options.accentColor != null || options.accentColorDark != null,
              onCheckedChange: (v) => set(
                options.copyWith(
                  accentColor: v ? ThemeOptionsPage.demoAccent : null,
                  accentColorDark: null,
                ),
              ),
            ),
            ui.ToggleRow(
              icon: Icons.crop_square,
              title: strings.themeOptionsRoundedCornersTitle,
              subtitle: strings.themeOptionsRoundedCornersDesc,
              isChecked: options.roundedCorners,
              onCheckedChange: (v) => set(options.copyWith(roundedCorners: v)),
            ),
            ui.ToggleRow(
              icon: Icons.format_size,
              title: strings.themeOptionsFontScalingTitle,
              subtitle: strings.themeOptionsFontScalingDesc,
              isChecked: options.fontScaling,
              onCheckedChange: (v) => set(options.copyWith(fontScaling: v)),
            ),
            ui.ToggleRow(
              icon: Icons.animation_outlined,
              title: strings.themeOptionsAnimationsTitle,
              subtitle: strings.themeOptionsAnimationsDesc,
              isChecked: options.animations,
              onCheckedChange: (v) => set(options.copyWith(animations: v)),
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: strings.themeOptionsBrandSection),
        ui.SettingsCard(
          children: [
            ui.ToggleRow(
              icon: Icons.badge_outlined,
              title: strings.themeOptionsBrandFooterTitle,
              subtitle: strings.themeOptionsBrandFooterDesc,
              isChecked: options.brandFooter,
              onCheckedChange: (v) => set(options.copyWith(brandFooter: v)),
            ),
          ],
        ),
        if (options.brandFooter) ui.BrandFooter(),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ios26
          ? Stack(
              children: [
                Positioned.fill(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: listView,
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 52,
                  left: 0,
                  right: 0,
                  child: ui.ScrollEdgeEffect(visible: _scrolled, height: 26),
                ),
                Align(alignment: Alignment.topCenter, child: header),
              ],
            )
          : Column(
              children: [
                header,
                Expanded(child: listView),
              ],
            ),
    );
  }
}
