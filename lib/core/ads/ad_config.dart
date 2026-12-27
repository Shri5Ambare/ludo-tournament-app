// lib/core/ads/ad_config.dart
import 'package:flutter/foundation.dart';

/// AdMob ad unit IDs and how often ads appear.
///
/// To earn money, create the ad units in AdMob, paste their IDs into
/// the three `_live` constants, and set `admobAppId` in
/// android/gradle.properties. These IDs are not secret.
class AdConfig {
  static const String _liveBannerId = '';
  static const String _liveInterstitialId = '';
  static const String _liveRewardedId = '';

  // Google's public test units: safe to tap, never earn money
  static const String _testBannerId = 'ca-app-pub-3940256099942544/9214589741';
  static const String _testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String _testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

  // Debug and profile builds always use test ads. Viewing or tapping your own
  // live ads can get an AdMob account suspended.
  static String get bannerId => _pick(_liveBannerId, _testBannerId);
  static String get interstitialId =>
      _pick(_liveInterstitialId, _testInterstitialId);

  static String get rewardedId => _pick(_liveRewardedId, _testRewardedId);

  static String _pick(String live, String test) =>
      kReleaseMode && live.isNotEmpty ? live : test;

  /// Finished games before the first full-screen ad.
  static const int adFreeGames = 1;

  /// Minimum time between full-screen ads.
  static const Duration minInterstitialGap = Duration(minutes: 3);
}
