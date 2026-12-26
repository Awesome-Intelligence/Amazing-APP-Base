import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:in_app_review/in_app_review.dart';
import 'package:kit/kit.dart';
import 'package:url_launcher/url_launcher.dart';

/// 应用内评价的平台网关（平台能力归 app 层；测试可注入假实现）。
///
/// 两条路径刻意分开，不能混用：
/// - [requestInAppReview]：系统原生评分框（Play In-App Review / StoreKit）。
///   有商店配额限制且**不回调是否展示**，只能用于「合适时机的自动引导」，
///   不能绑在按钮上，设备不支持时也**不会**自动跳商店（避免未经同意打断用户）。
/// - [openStoreReviewPage]：直达商店写评价页 / 详情页。
///   用于设置页等**用户主动点击**的常驻入口 —— 不受系统评分配额限制、
///   一定能打开页面，符合两家商店对手动入口的要求。
abstract class AppReviewGateway {
  Future<bool> requestInAppReview();
  Future<bool> openStoreReviewPage();
}

/// 基于 `in_app_review` 的默认实现。
class InAppReviewGateway implements AppReviewGateway {
  InAppReviewGateway({
    InAppReview? review,
    String appStoreId = const String.fromEnvironment('APP_STORE_ID'),
    String webStoreUrl = const String.fromEnvironment('REVIEW_STORE_URL'),
  }) : _review = review ?? InAppReview.instance,
       _appStoreId = appStoreId.trim(),
       _webStoreUrl = webStoreUrl.trim();

  final InAppReview _review;

  /// App Store 纯数字 ID（不是 bundle id），通过 `--dart-define=APP_STORE_ID=...` 注入。
  final String _appStoreId;

  /// Web 端手动入口跳商店的 https 链接（可选，`--dart-define=REVIEW_STORE_URL=...`）。
  final String _webStoreUrl;

  @override
  Future<bool> requestInAppReview() async {
    if (kIsWeb) return false;
    try {
      if (!await _review.isAvailable()) {
        KitLog.app.info('当前设备不支持系统评分框，本次跳过（不自动跳商店）');
        return false;
      }
      await _review.requestReview();
      return true;
    } catch (e) {
      KitLog.app.warning('请求系统评分失败：${KitLog.redact(e.toString())}');
      return false;
    }
  }

  @override
  Future<bool> openStoreReviewPage() async {
    try {
      if (kIsWeb) {
        if (_webStoreUrl.isEmpty) {
          KitLog.app.warning('未配置 REVIEW_STORE_URL，Web 端无法打开商店评价页');
          return false;
        }
        return await launchUrl(
          Uri.parse(_webStoreUrl),
          mode: LaunchMode.externalApplication,
        );
      }

      if (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) {
        if (!StoreReviewLinks.isValidAppStoreId(_appStoreId)) {
          KitLog.app.warning(
            'iOS/macOS 打开商店评价页需要纯数字 APP_STORE_ID（不能填 bundle id），当前未正确配置',
          );
          return false;
        }
        // in_app_review 的 iOS/macOS openStoreListing 内部已拼 ?action=write-review。
        await _review.openStoreListing(appStoreId: _appStoreId);
        return true;
      }

      // Android 原生插件自动读取 context.packageName 拼 Play 商店链接。
      await _review.openStoreListing();
      return true;
    } catch (e) {
      KitLog.app.warning('打开商店评价页失败：${KitLog.redact(e.toString())}');
      return false;
    }
  }
}

/// 兼容旧调用的便捷入口：只请求系统评分框（不做自动跳商店兜底）。
Future<void> requestDemoReview({InAppReview? review}) async {
  await InAppReviewGateway(review: review).requestInAppReview();
}

/// 设置页「去商店评价」手动入口：直达商店写评价页，不走有配额的 `requestReview`。
Future<bool> openDemoStoreReviewPage() =>
    InAppReviewGateway().openStoreReviewPage();
