import 'package:share_plus/share_plus.dart';

/// 分享能力（平台能力，归 app 层；测试注入假实现）。
abstract class ShareService {
  Future<void> shareText(String text, {String? subject});
}

/// share_plus 的系统分享面板实现。
class PlatformShareService implements ShareService {
  const PlatformShareService();

  @override
  Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  }
}

/// demo 应用的分享链接（占位；真实项目换成自己的落地页 / 商店链接）。
const String demoShareLink = 'https://example.com/todo';
