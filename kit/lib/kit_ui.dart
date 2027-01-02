/// kit 的 **Flutter 层**：主题 + UI 组件 + 文案。
///
/// 与 `package:kit/kit.dart`（纯 Dart 数据层）分开导出，是因为两者依赖不同：
/// - `kit.dart` 只依赖 dart 核心库，小程序端 / CLI / 契约校验可以只依赖它；
/// - `kit_ui.dart` 依赖 Flutter，只能在 Flutter 工程里用。
///
/// 主题：
/// - `AppTheme` / `KitApp` —— 主题入口（一步到位带 MaterialApp）
/// - `KitAppShell` —— 带 `AppSettings` 的应用外壳（3 套预设风格 + 跟随系统深浅 + 中英切换）
/// - `ThemeOptions` —— 入口声明的主题开关（风格集合 / 玻璃 / 壁纸 / 纸纹 / 深色 /
///   品牌页脚 / 强调色 / 圆角 / 字体缩放 / 动效 / SF Symbols / iOS 26 配色
///   `iosPalette: system | mono`；默认全开 = 原行为）
/// - `KitTheme.of(context)` —— 取 tokens（颜色/扩展色/排版/圆角/标签色）
/// - `tokensFor(..., highContrast:, boldText:)` / `ios26BoldTextTheme` ——
///   增强对比度与粗体文本（Bold Text）的 iOS 26 色板/排版；`accessibleFontWeight` 供组件显式字重跟随
/// - `kitThemeData(tokens)` —— 自己写 MaterialApp 时用；
///   `tokensFor(style, isDark, highContrast: true)` 取「增强对比度」专用 tokens
///   （`KitApp` / `KitAppShell` 已自动挂 `highContrastTheme`）
/// - `themedCorner` / `themedControlRadius` / `themedConcentricRadius` /
///   `themedAccentTextColor`（小号蓝字自动用 ≥4.5:1 加深蓝）/ `themedStrokeWidth` /
///   `themedDisabledContentColor` / `themedSpace` / `themedInsets` / `tagColor`
/// - 无障碍回退：`highContrastOf`（`MediaQuery.highContrast`）、
///   `reduceTransparencyOf`（`KitTheme.reduceTransparency` 或系统高对比）——玻璃与
///   `ScrollEdgeEffect` 开启回退时不挂 `BackdropFilter`，改高不透明实色底或纯渐变；
///   `reduceBrightnessOf`（iOS 26.4「减少明亮效果」）收敛镜面高光与按压闪亮；
///   `glassTintLevelOf` / `LiquidGlassTintLevel`（iOS 27 透明度滑块：超透明 ↔ 完全着色）
/// - 动效：`motionDuration` / `motionDisabled`（合并系统减动效）/ `motionAllowsTransform` /
///   `motionCurve`（iOS 26 用弹簧近似曲线）
/// - 图标：`themedIcon`（iOS 26 换打包的官方 SF Symbols，Swiss / E-Ink 挑 sharp / outlined 变体）；
//   `KitSymbols` / `KitIcon` / `KitIconSize`（统一 SF 线条风格与尺寸档的语义图标集）
/// - 质感（可选组件）：`VibrancyBackdrop`（毛玻璃）/ `PaperTexture`（电子纸网点）
/// - 3 套预设：`swissThemeTokens` / `eInkThemeTokens` / `ios26ThemeTokens`
///
/// 组件：
/// - 骨架：统一页头 `KitHeader` + 页面骨架 `KitHeaderScaffold`（`Header` 为兼容旧名）/ `SettingsScreen` / `SettingsSectionHeader` / `SettingsCard`
/// - 搜索：`KitSearchBar` / `SearchToggleButton`
/// - 日历：`AppCalendar` / `CalendarDay` / `CalendarViewMode`
/// - 占位：`SkeletonTextLine` / `SkeletonRect` / `SkeletonCircle` /
///   `SkeletonListItem` / `SkeletonCard` / `SkeletonGridItem` + 4 个预设骨架屏
/// - 空态三级：`EmptyStateView`（图标圆底 + 标题 + 副标题 + 行动，整页引导）/
///   `EmptyState` / `EmptyStates`（整页原生控件式，无大图标）与 `EmptyHintRow`（分组一行次级提示）
/// - 聊天输入：`ChatComposerBar`（玻璃胶囊 + 发送状态按钮 + 语音入口 + 忙碌指示）
/// - 反馈：`AppNotice` / `NoticeSeverity` / `showAppNotice` / `LoadingIndicator` /
///   `LoadingOverlay` / `CenteredLoading`
/// - 进度：`LinearProgressBar` / `CircularProgressIndicatorWithText` / `StatusMark`
/// - 按钮：`PrimaryButton` / `SecondaryButton` / `SmallSecondaryButton` /
///   `FilledIconButton` / `TextActionButton` / `KitFloatingActionButton`
///   （iOS 26 为 Liquid Glass 浮动主按钮，其它主题回退 M3 FAB）
/// - 列表行：`AppSettingsRow` / `AppSettingsIcon` / `AppIconTile` / `ToggleRow` / `FieldRow` / `FieldGroup`（字段行范式）
/// - 卡片：`AppCard` / `SmallCard` / `CardTitle` / `StatsCard` / `StatItem`
///   表面层级：`SurfacePanel` / `SurfaceLayer` / `GroupedSection`（禁止卡中套卡）/
///   `HairlineSeparator` / `QuoteIndent` / `GlassFloatingBar`
/// - iOS 26 液态玻璃：`LiquidGlass`（含 `LiquidGlassVariant.regular/clear` 与无障碍回退）/
///   `LiquidGlassBackdrop` / `KitPageBackdrop`（路由页不透明底衬，转场时不透旧页）/
///   `ScrollEdgeEffect`（玻璃只用于功能浮层）
/// - 菜单：`SimpleMenuButton` / `SimpleMenuItem` / `ActionMenuRow` / `SelectDropdown`
/// - 导航：`AppBottomNavigation` / `BottomNavItem` / `PageIndicator`；
///   统一外壳入口 `KitShell`（主题层 `KitAppShell` + 导航层 `KitAdaptiveShell` 一次声明，
///   窄屏推挤式侧边栏默认可见可开；路由模式配 `KitShellNavigation` / `KitShellRoute`）+
///   导航声明 `KitShellNavigation` / `KitAdaptiveShell`（宽屏侧栏 / 窄屏底栏，可折叠、分组、
///   底部固定区）+ Trace 同款侧边栏 `KitSidebar` / `KitNavDestination` / `KitSidebarAction` /
///   `KitSidebarProfile` + 底部栏 `KitSidebarBottomBar`（设置圆钮 + 搜索胶囊 + 新建圆钮，
///   搜索 `KitSidebarSearch` / `KitSidebarSearchController` / `KitSidebarSearchPage`）+
///   页头入口 `KitSidebarButton` / 作用域 `KitShellScope`
/// - 通知：`AppNotificationList`
/// - 头像：`UserAvatar` / `AvatarStack` / `ExpandedAvatarRow` / `ContactItem`
/// - 网格：`adaptiveGridColumns` / `adaptiveGridDelegate` / `gridSpacingFor`
/// - 动效：`CollapsibleSection` / `AnimatedContentSwitch` / `M3Motion` / `motionDuration`
/// - 首次引导：`OnboardingFlow` / `OnboardingPage`（全屏分页 + 跳过 + 圆点）；
///   `FeatureIntroSheet` / `FeatureIntroItem`（iOS 系统应用风格欢迎页：图标组 + 功能列表 + 胶囊继续）
/// - 弹窗：`ConfirmDialog` / `SelectDialog` / `DeleteConfirmDialog` /
///   `InputDialog` / `LoadingDialog`；外壳函数 `kitDialogShell` 在
///   `dialog_shell.dart` 定义并由 `kit_ui.dart` 直接导出（iOS 26 为 32 圆角玻璃卡）
/// - 顶栏主操作：`Header(prominentLabel: ..., onProminentTap: ...)` —— iOS 26 下为 trailing
///   强调色染色胶囊（每栏最多一个，支持 `prominentLoading`）
/// - 更新提示：`UpdateDialog` / `UpdateBanner` / `UpdateRequiredPage`
/// - 增长/容错：`OfflineBanner` / `StartupErrorScreen`
/// - 品牌：`BrandFooter`（设置页底部「关于」区：App logo/名称/版本 + 公司 logo；
///   `showBrandLogo: false` 退回文字字标）
/// - 今日摘要：`TodayBriefCard`（所有入口共用 `todayBriefText` 这一句）
/// - 写操作结果：`showUndoableResult`（文案与模型看到的是同一句）
/// - 标注/复习：`AnnotatableRichText`（连续富文本 + 圆角荧光高亮 + 徽章 + 就近展开）/
///   `KitSelectionMenu` / `KitSelectionMenuItem`（系统选字后的小横排玻璃菜单：标注提问/高亮/复制）/
///   `AnnotationExpansionPanel` / `AnnotationNumberBadge`（圆底数字徽章）/ `AnnotationBadgeChip` /
///   `AnnotationReviewList` / `AnnotationReviewItem` / `AnnotationJumpTarget` /
///   `BatchQuestionBar`
/// - agent：`ChatMessage` / `ChatMessageList` / `ChatStepsFold` / `ChatStepRow` /
///   `ToolApprovalCard`
/// - 消息操作：`KitMessageActionBar` / `KitMessageAction`（已完成回答的操作行：
///   图标+无障碍标签、44pt 热区、按状态显隐/禁用/激活、只用主题 token）；
///   `KitMessageEditField`（用户提问原位编辑态：预填原文、取消、保存并重答，
///   空内容禁用保存）；系统朗读平台通道 `MethodChannelTtsService`（`kit/tts`）
/// - 会员：`MembershipPaywall` / `QuotaPaywall` / `QuotaReason` / `UpgradeSheet`
///
/// 模板（所有页面按它实现）：
/// - `KitListScreen` / `ListViewMode` / `KitListItem` / `KitListItemCard`
/// - `KitFormScreen` / `FormSection` / `KitFormField`
///
/// 日期显示：`currentLanguageOf` / `formatYearMonth` / `formatShortDate` /
/// `formatFullDate` / `formatRelativeTime`
///
/// 文案：`KitStrings` / `KitStringsScope`（底座通用文案）；
/// 应用自有文案：`AppStrings` / `AppStringsScope`（泛型注入，`AppStringsScope.of<T>()`）
library kit_ui;

// 会员 UI 的入参类型（`PlanOption` / `PlanFeature` 等）来自 membership 包。
// 顺带导出这几个，业务只 import kit_ui 就能构造升级页。
export 'package:kit_membership/membership.dart'
    show Plan, PlanCatalog, PlanFeature, PlanOption, QuotaLimit, QuotaPeriod;

// 主题
export 'src/theme/app_theme.dart';
export 'src/theme/color_schemes.dart';
export 'src/theme/extended_colors.dart';
export 'src/theme/ios26_colors.dart';
export 'src/theme/ios26_palette.dart';
export 'src/theme/ios26_surfaces.dart';
export 'src/theme/ios26_text_marks.dart';
export 'src/theme/ios26_typography.dart';
export 'src/theme/kit_icons.dart';
export 'src/theme/kit_symbols.dart';
export 'src/theme/sf_symbol_icons.dart';
export 'src/theme/kit_shapes.dart';
export 'src/theme/kit_spacing.dart';
export 'src/theme/kit_theme.dart';
export 'src/theme/motion.dart';
export 'src/theme/palettes.dart';
export 'src/theme/theme_options.dart';
export 'src/theme/theme_tokens.dart';
export 'src/theme/typography_tokens.dart';

// 文案
export 'src/i18n/app_strings.dart';
export 'src/i18n/kit_strings.dart';
export 'src/i18n/kit_strings_extra.dart';
export 'src/i18n/kit_strings_sidebar.dart';
export 'src/i18n/kit_strings_ai.dart';
export 'src/i18n/kit_strings_local_ai.dart';
export 'src/i18n/kit_strings_tts.dart';
export 'src/i18n/kit_strings_ai_providers.dart';
export 'src/i18n/theme_options_strings.dart';
export 'src/i18n/theme_style_labels.dart';

// 外壳
// 统一入口：KitShell（主题层 + 导航层一次声明，内部组装 KitAppShell + KitAdaptiveShell）
// 旧入口保留兼容：KitAppShell（主题层）、KitAdaptiveShell（导航层）
export 'src/ui/shell/kit_app_shell.dart';
export 'src/ui/shell/kit_shell.dart';
export 'src/ui/shell/kit_shell_scope.dart';
export 'src/ui/shell/kit_sidebar.dart';
export 'src/ui/shell/kit_sidebar_bottom_bar.dart';
export 'src/ui/shell/kit_sidebar_search_page.dart';
export 'src/ui/shell/kit_sidebar_profile.dart';
export 'src/ui/shell/kit_adaptive_shell.dart';
export 'src/ui/shell/kit_push_sidebar.dart';

// 异步状态：四态密封类 + mapUiState / uiStateOf。
// 页面用它承载加载/成功/失败，不要每个页面各写一套 isLoading+data+error。
export 'src/ui/state/ui_state.dart';

// 组件
// 首次引导（页面内容由 app 给，底座只管流程与样式）。
export 'src/ui/onboarding/onboarding_flow.dart';
export 'src/ui/onboarding/feature_intro_sheet.dart';

export 'src/ui/components/active_filters_bar.dart';
export 'src/ui/components/adaptive_grid.dart';
export 'src/ui/components/avatar.dart';
export 'src/ui/components/bottom_navigation.dart';
export 'src/ui/components/brand_footer.dart';
export 'src/ui/components/buttons.dart';
export 'src/ui/components/calendar.dart';
export 'src/ui/components/cards.dart';
export 'src/ui/components/chips.dart';
export 'src/ui/components/dialogs.dart';
export 'src/ui/components/dialog_shell.dart';
export 'src/ui/components/dropdowns.dart';
export 'src/ui/components/empty_state.dart';
export 'src/ui/components/empty_state_view.dart';
export 'src/ui/components/chat_composer_bar.dart';
export 'src/ui/components/field_row.dart';
export 'src/ui/components/feedback.dart';
export 'src/ui/components/action_toast.dart';
export 'src/ui/components/header.dart';
export 'src/ui/components/kit_header.dart';
export 'src/ui/components/kit_header_frost.dart';
export 'src/ui/components/kit_header_layout.dart';
export 'src/ui/components/kit_header_scaffold.dart';
export 'src/ui/components/ios26_alert.dart';
export 'src/ui/components/kit_bottom_sheet.dart';
export 'src/ui/components/kit_icon_button.dart';
export 'src/ui/components/list_items.dart';
export 'src/ui/components/liquid_glass.dart';
export 'src/ui/components/scroll_edge_effect.dart';
export 'src/ui/components/menu.dart';
export 'src/ui/components/motion.dart';
export 'src/ui/components/notification_list.dart';
export 'src/ui/components/offline_banner.dart';
export 'src/ui/components/page_backdrop.dart';
export 'src/ui/components/page_indicator.dart';
export 'src/ui/components/paper_texture.dart';
export 'src/ui/components/progress.dart';
export 'src/ui/components/removable_chip.dart';
export 'src/ui/components/search_bar.dart';
export 'src/ui/components/settings_rows.dart';
export 'src/ui/components/skeleton.dart';
export 'src/ui/components/startup_error_screen.dart';
export 'src/ui/components/stats.dart';
export 'src/ui/components/surfaces.dart';
export 'src/ui/components/status_mark.dart';
export 'src/ui/components/swipe_delete.dart';
export 'src/ui/components/kit_slider.dart';
export 'src/ui/components/tag_text.dart';
export 'src/ui/components/text_fields.dart';
export 'src/ui/components/today_brief_card.dart';
export 'src/ui/components/toggle_row.dart';
export 'src/ui/components/local_ai.dart';
export 'src/ui/components/ai_providers.dart';
export 'src/ui/components/scroll_to_top.dart';
export 'src/ui/components/undo_history.dart';
export 'src/ui/components/update_banner.dart';
export 'src/ui/components/update_dialog.dart';
export 'src/ui/components/vibrancy_backdrop.dart';
export 'src/ui/agent/chat_message.dart';
export 'src/ui/agent/chat_message_list.dart';
export 'src/ui/agent/chat_message_mapper.dart';
export 'src/ui/agent/message_action_bar.dart';
export 'src/ui/agent/message_edit_field.dart';
export 'src/ui/agent/tool_approval_card.dart';

// 系统朗读平台通道实现（通道名 `kit/tts`，原生侧按平台接线）。
export 'src/tts/method_channel_tts_service.dart';
export 'src/tts/method_channel_tts_queue_engine.dart';

// 富文本 / 标注组件（配套 package:kit 的 RichDocument / TextAnnotation / BatchQuestionContract）
export 'src/ui/rich/number_badge.dart';
export 'src/ui/rich/annotation_expansion_panel.dart';
export 'src/ui/rich/annotatable_rich_text.dart';
export 'src/ui/rich/kit_selection_menu.dart';
export 'src/ui/rich/annotation_review_list.dart';
export 'src/ui/rich/batch_question_bar.dart';

// 日期显示
export 'src/ui/format/date_display.dart';
// 今日摘要那句话（各入口共用）。
export 'src/ui/format/brief_text.dart';

// 会员
export 'src/ui/membership/paywall.dart';
export 'src/ui/membership/upgrade_sheet.dart';

// 设置页
export 'src/ui/settings/settings_screen.dart';
export 'src/ui/settings/ai_provider_settings_panel.dart';

// 模板屏
export 'src/ui/templates/form_screen.dart';
export 'src/ui/templates/list_screen.dart';
