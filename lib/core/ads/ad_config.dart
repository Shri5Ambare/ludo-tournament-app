// lib/core/ads/ad_config.dart
import 'package:flutter/foundation.dart';

/// AdMob ad unit IDs and how often ads appear.
///
/// The app ID is `admobAppId` in android/gradle.properties. None of these IDs
/// are secret.
class AdConfig {
  static const String _liveBannerId = 'ca-app-pub-3402298110573187/6712629726';
  static const String _liveInterstitialId = 'ca-app-pub-3402298110573187/4086466382';
  static const String _liveRewardedId = 'ca-app-pub-3402298110573187/9147221379';

  // Google's public test units: safe to tap, never earn money
  static const String _testBannerId = 'ca-app-pub-3940256099942544/9214589741';
  static const String _testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String _testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

  /// Real ads only appear in release builds made without TEST_ADS.
  /// build_apk.sh sets TEST_ADS for every build that isn't signed for Google
  /// Play, because tapping your own live ads can get an AdMob account suspended.
  static const bool useLiveAds =
      kReleaseMode && !bool.fromEnvironment('TEST_ADS');

  static const String bannerId = useLiveAds ? _liveBannerId : _testBannerId;
  static const String interstitialId =
      useLiveAds ? _liveInterstitialId : _testInterstitialId;
  static const String rewardedId = useLiveAds ? _liveRewardedId : _testRewardedId;

  @visibleForTesting
  static const List<String> liveIds = [_liveBannerId, _liveInterstitialId, _liveRewardedId];

  /// Finished games before the first full-screen ad.
  static const int adFreeGames = 1;

  /// Minimum time between full-screen ads.
  static const Duration minInterstitialGap = Duration(minutes: 3);
}
