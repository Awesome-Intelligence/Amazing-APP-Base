import 'package:demo/platform/app_review_service.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_review/in_app_review.dart';

class _FakeInAppReview implements InAppReview {
  bool available = true;
  bool throwOnRequest = false;
  int requestCalls = 0;
  final List<String?> openListingAppStoreIds = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> requestReview() async {
    if (throwOnRequest) throw StateError('store unavailable');
    requestCalls++;
  }

  @override
  Future<void> openStoreListing({
    String? appStoreId,
    String? microsoftStoreId,
  }) async {
    openListingAppStoreIds.add(appStoreId);
  }
}

void main() {
  group('InAppReviewGateway', () {
    test('系统评分框不可用时直接跳过，绝不自动跳商店', () async {
      final fake = _FakeInAppReview()..available = false;
      final gateway = InAppReviewGateway(review: fake, appStoreId: '1234567890');

      expect(await gateway.requestInAppReview(), isFalse);
      expect(fake.requestCalls, 0);
      expect(fake.openListingAppStoreIds, isEmpty);
    });

    test('系统评分框可用时调 requestReview；异常被吞掉并返回 false', () async {
      final fake = _FakeInAppReview();
      final gateway = InAppReviewGateway(review: fake, appStoreId: '1234567890');

      expect(await gateway.requestInAppReview(), isTrue);
      expect(fake.requestCalls, 1);
      expect(fake.openListingAppStoreIds, isEmpty);

      fake.throwOnRequest = true;
      expect(await gateway.requestInAppReview(), isFalse);
      expect(fake.openListingAppStoreIds, isEmpty);
    });

    test('手动入口在 iOS 只跳商店写评价页（纯数字 ID），不碰 requestReview', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final fake = _FakeInAppReview();
        final gateway = InAppReviewGateway(
          review: fake,
          appStoreId: ' 1234567890 ',
        );
        expect(await gateway.openStoreReviewPage(), isTrue);
        expect(fake.openListingAppStoreIds, ['1234567890']);
        expect(fake.requestCalls, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('手动入口在 iOS 遇到空 ID 或 bundle id 时安全失败，不拼坏链接', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        for (final badId in ['', 'com.example.todo']) {
          final fake = _FakeInAppReview();
          final gateway = InAppReviewGateway(review: fake, appStoreId: badId);
          expect(await gateway.openStoreReviewPage(), isFalse);
          expect(fake.openListingAppStoreIds, isEmpty);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('手动入口在 Android 调 openStoreListing（由插件取包名）', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        final fake = _FakeInAppReview();
        final gateway = InAppReviewGateway(review: fake);
        expect(await gateway.openStoreReviewPage(), isTrue);
        expect(fake.openListingAppStoreIds, [null]);
        expect(fake.requestCalls, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
