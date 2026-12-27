// lib/core/ads/interstitial_policy.dart
import 'ad_config.dart';

/// Decides when a full-screen ad is allowed, so players aren't flooded.
class InterstitialPolicy {
  final DateTime Function() _now;
  int _gamesFinished = 0;
  DateTime? _lastShown;

  InterstitialPolicy({DateTime Function()? now}) : _now = now ?? DateTime.now;

  void onGameFinished() => _gamesFinished++;
  void onAdShown() => _lastShown = _now();

  bool get canShow {
    final last = _lastShown;
    return _gamesFinished > AdConfig.adFreeGames &&
        (last == null ||
            _now().difference(last) >= AdConfig.minInterstitialGap);
  }
}
