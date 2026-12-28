// Copied by `/add-ads` to test/unit/core/admob/ (the relative import below
// resolves the same way in the template and in the app).
import 'package:flutter_test/flutter_test.dart';

import '../../../../lib/core/admob/ads/ads_flags.dart';

void main() {
  group('ADS_MODE not given', () {
    test('ads stay on and isFullAds follows the app', () {
      final flags = AdsFlags(adsMode: '');
      expect(flags.fixedMode, isNull);
      expect(flags.adsEnabled, isTrue);
      expect(flags.isFullAds, isFalse);
      flags.isFullAds = true;
      expect(flags.isFullAds, isTrue);
    });
  });

  group('ADS_MODE fixed by the build', () {
    test('full: full ads, and remote config cannot switch it off', () {
      final flags = AdsFlags(adsMode: 'full');
      expect(flags.fixedMode, AdsMode.full);
      expect(flags.adsEnabled, isTrue);
      flags.isFullAds = false;
      expect(flags.isFullAds, isTrue);
    });

    test('normal: normal ads, and remote config cannot switch to full', () {
      final flags = AdsFlags(adsMode: 'normal');
      expect(flags.adsEnabled, isTrue);
      flags.isFullAds = true;
      expect(flags.isFullAds, isFalse);
    });

    test('none: every ad off', () {
      final flags = AdsFlags(adsMode: 'none');
      expect(flags.fixedMode, AdsMode.none);
      expect(flags.adsEnabled, isFalse);
      expect(flags.isFullAds, isFalse);
    });
  });

  test(
    'a typo in ADS_MODE fails instead of building with remote-config ads',
    () {
      expect(() => AdsFlags(adsMode: 'ful'), throwsArgumentError);
    },
  );
}
