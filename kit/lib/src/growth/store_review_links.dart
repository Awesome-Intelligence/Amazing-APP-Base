/// 商店评价页的纯链接拼接 —— 只拼字符串，不碰 `url_launcher` 或平台插件。
///
/// 为什么放底座：两家商店的「写评价直达链接」格式和参数是固定公共知识，
/// 而拼错 ID 格式（比如把 bundle id 塞进 iOS 的 `id<数字>` 位置）在真机上表现为
/// 「点了没反应或打不开页面」，放到纯函数里能直接用单测钉死。
library;

class StoreReviewLinks {
  const StoreReviewLinks._();

  /// Apple 的 App Store ID 是一串纯数字（App Store Connect → App 信息里的 Apple ID），
  /// 不是 `com.example.app` 这种 bundle id。
  static bool isValidAppStoreId(String? appStoreId) {
    if (appStoreId == null) return false;
    final trimmed = appStoreId.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(r'^\d+$').hasMatch(trimmed);
  }

  static bool isValidPackageName(String? packageName) {
    if (packageName == null) return false;
    final trimmed = packageName.trim();
    return trimmed.isNotEmpty &&
        !trimmed.contains(RegExp(r'\s')) &&
        !trimmed.contains('/') &&
        !trimmed.contains('?');
  }

  /// App Store 写评价页（带 `action=write-review`，Apple 官方推荐的手动评价入口）。
  ///
  /// 非纯数字 ID 直接抛 [ArgumentError]：宁可开发期早暴露，不要带着坏链接上架。
  static Uri appStoreWriteReviewUrl(String appStoreId) {
    final id = appStoreId.trim();
    if (!isValidAppStoreId(id)) {
      throw ArgumentError.value(
        appStoreId,
        'appStoreId',
        '必须是 App Store 纯数字 ID（Apple ID），不能传 bundle id',
      );
    }
    return Uri.parse('https://apps.apple.com/app/id$id?action=write-review');
  }

  /// App Store 应用详情页（不要求能写评价的入口可用它）。
  static Uri appStorePageUrl(String appStoreId) {
    final id = appStoreId.trim();
    if (!isValidAppStoreId(id)) {
      throw ArgumentError.value(
        appStoreId,
        'appStoreId',
        '必须是 App Store 纯数字 ID（Apple ID）',
      );
    }
    return Uri.parse('https://apps.apple.com/app/id$id');
  }

  /// Google Play 网页商店详情页（浏览器 / 无 Play Store 设备也能打开的 https 链接）。
  static Uri playStoreListingUrl(String packageName) {
    final pkg = packageName.trim();
    if (!isValidPackageName(pkg)) {
      throw ArgumentError.value(packageName, 'packageName', '包名格式不合法');
    }
    return Uri.parse(
      'https://play.google.com/store/apps/details?id=${Uri.encodeComponent(pkg)}',
    );
  }

  /// Google Play 原生跳转协议（`market://`），在装有 Play 商店的 Android 上直达。
  static Uri playStoreMarketUri(String packageName) {
    final pkg = packageName.trim();
    if (!isValidPackageName(pkg)) {
      throw ArgumentError.value(packageName, 'packageName', '包名格式不合法');
    }
    return Uri.parse('market://details?id=${Uri.encodeComponent(pkg)}');
  }
}
