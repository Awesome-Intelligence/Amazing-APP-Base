import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

/// 腾讯位置服务凭据与平台能力判断。
///
/// Key 不进版本库，统一在运行时由 `--dart-define` 注入：
///
/// ```bash
/// flutter run -d android \
///   --dart-define=TENCENT_MAP_ANDROID_KEY=你的_android_key \
///   --dart-define=TENCENT_MAP_IOS_KEY=你的_ios_key
/// ```
///
/// 申请入口：https://lbs.qq.com/ → 控制台 → 创建应用 → 添加 Key，
/// 按平台绑定 Android 包名（`com.androidkit.demo`）与 iOS Bundle ID。
/// 客户端 Key 有被抓包的风险，正式商用请在控制台配置包名 / Bundle ID 白名单，
/// 或由自有后端代理鉴权。
class TencentMapConfig {
  const TencentMapConfig({String? androidKey, String? iosKey})
      : androidKey = androidKey ?? androidKeyFromDefine,
        iosKey = iosKey ?? iosKeyFromDefine;

  static const String androidKeyFromDefine =
      String.fromEnvironment('TENCENT_MAP_ANDROID_KEY');

  static const String iosKeyFromDefine =
      String.fromEnvironment('TENCENT_MAP_IOS_KEY');

  final String androidKey;
  final String iosKey;

  /// 官方 `flutter_tencent_map` 只实装了 Android / iOS；Web 与桌面走降级页。
  static bool get isNativePlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// 当前运行平台对应的 Key（iOS 取 iosKey，其余取 androidKey）。
  String get activeKey =>
      defaultTargetPlatform == TargetPlatform.iOS ? iosKey : androidKey;

  bool get hasKey => activeKey.isNotEmpty;

  bool get isReady => isNativePlatform && hasKey;
}
