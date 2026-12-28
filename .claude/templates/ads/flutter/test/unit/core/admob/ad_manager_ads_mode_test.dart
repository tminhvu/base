// Copied by `/add-ads` to test/unit/core/admob/. Needs the ads packages, so
// it only runs inside an app that has the ads layer.
import 'package:flutter_test/flutter_test.dart';

import '../../../../lib/core/admob/ads/ad_enums.dart';
import '../../../../lib/core/admob/ads/ad_manager.dart';
import '../../../../lib/core/admob/ads/ads_flags.dart';

void main() {
  test(
    'ADS_MODE=none turns every placement off before remote config is read',
    () {
      final manager = AdManager(flags: AdsFlags(adsMode: 'none'));
      for (final placement in AdMobKeys.values) {
        expect(manager.isAdEnabled(placement), isFalse, reason: placement.name);
      }
    },
  );
}
