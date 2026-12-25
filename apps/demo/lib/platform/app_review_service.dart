import 'package:in_app_review/in_app_review.dart';
import 'package:kit/kit.dart';

/// demo 的 App Store id —— 打开商店评价页时 iOS / macOS 需要它，真实项目换成自己的。
const String demoAppStoreId = 'com.example.todo';

/// 请求应用内评分（平台能力，归 app 层）。
///
/// 策略（什么时候该弹）在 kit 的 `RatingPromptPolicy` 里，这里只管平台调用：
/// 1. 优先走 in_app_review 的系统评分框（Android Play In-App Review / iOS
///    SKStoreReviewController）；
/// 2. 当前设备不支持时退化为打开商店评价页；
/// 3. 任何异常都静默记日志 —— 评分入口不该把 app 弄崩。
Future<void> requestDemoReview({InAppReview? review}) async {
  final impl = review ?? InAppReview.instance;
  try {
    if (await impl.isAvailable()) {
      await impl.requestReview();
    } else {
      await impl.openStoreListing(appStoreId: demoAppStoreId);
    }
  } catch (e) {
    KitLog.app.warning('请求评分失败：${KitLog.redact(e.toString())}');
  }
}
