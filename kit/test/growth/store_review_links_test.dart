import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('StoreReviewLinks', () {
    test('App Store ID 必须是纯数字，拒绝 bundle id', () {
      expect(StoreReviewLinks.isValidAppStoreId('1234567890'), isTrue);
      expect(StoreReviewLinks.isValidAppStoreId(' 1234567890 '), isTrue);
      expect(StoreReviewLinks.isValidAppStoreId('com.example.todo'), isFalse);
      expect(StoreReviewLinks.isValidAppStoreId(''), isFalse);
      expect(StoreReviewLinks.isValidAppStoreId(null), isFalse);

      expect(
        StoreReviewLinks.appStoreWriteReviewUrl(' 1234567890 ').toString(),
        'https://apps.apple.com/app/id1234567890?action=write-review',
      );
      expect(
        () => StoreReviewLinks.appStoreWriteReviewUrl('com.example.todo'),
        throwsArgumentError,
      );
    });

    test('Google Play 链接支持 https 与 market scheme，拒绝非法包名', () {
      expect(
        StoreReviewLinks.playStoreListingUrl('com.example.todo').toString(),
        'https://play.google.com/store/apps/details?id=com.example.todo',
      );
      expect(
        StoreReviewLinks.playStoreMarketUri('com.example.todo').toString(),
        'market://details?id=com.example.todo',
      );
      expect(
        () => StoreReviewLinks.playStoreListingUrl('a/b?c'),
        throwsArgumentError,
      );
      expect(() => StoreReviewLinks.playStoreListingUrl('  '), throwsArgumentError);
    });
  });
}
