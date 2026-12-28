// lib/core/ads/ad_service.dart
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_config.dart';

final adServiceProvider = Provider<AdService>((ref) => AdService());

/// AdMob consent, setup and reward videos. Ads run on Android only; on other
/// platforms every method does nothing.
class AdService {
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// True once consent allows ads and the SDK has started.
  final ValueNotifier<bool> isReady = ValueNotifier(false);
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  /// True where the law doesn't ask for consent first. Statistics wait for it.
  final ValueNotifier<bool> consentFree = ValueNotifier(false);

  /// Whether a reward video can be offered right now.
  final ValueNotifier<bool> rewardedReady = ValueNotifier(false);
  bool _isStarting = false;
  bool _consentCheckFailed = false;

  /// Asks for consent where the law requires it, then starts the ads SDK.
  Future<void> initialize() async {
    if (!isSupported) return;
    _consentCheckFailed = false;
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => ConsentForm.loadAndShowConsentFormIfRequired((_) => _start()),
        (error) {
          debugPrint('Ad consent update failed: ${error.message}');
          _consentCheckFailed = true;
          _start(); // Consent from an earlier session may still be valid
        },
      );
    } catch (e) {
      debugPrint('Ads unavailable: $e');
    }
  }

  /// Tries again if the game was opened without internet. Does nothing once
  /// ads are running or the player has been asked for consent.
  void retryIfOffline() {
    if (!isReady.value && _consentCheckFailed) initialize();
  }

  Future<void> _start() async {
    try {
      final info = ConsentInformation.instance;
      privacyOptionsRequired.value =
          await info.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
      consentFree.value =
          await info.getConsentStatus() == ConsentStatus.notRequired;
      if (isReady.value || _isStarting || !await info.canRequestAds()) return;
      _isStarting = true;
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      await MobileAds.instance.initialize();
      isReady.value = true;
      await _startPreloading();
    } catch (e) {
      debugPrint('Ads failed to start: $e');
    } finally {
      _isStarting = false;
    }
  }

  void showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((_) => _start());

  /// Keeps reward videos ready, so some can still be offered when the internet
  /// drops. The SDK replaces each one that is used or about to expire (after
  /// about an hour) and retries by itself once a connection is back.
  Future<void> _startPreloading() => RewardedAdPreloader.start(
        preloadId: AdConfig.rewardedId,
        preloadConfiguration: const PreloadConfiguration(
          adUnitId: AdConfig.rewardedId,
          bufferSize: AdConfig.rewardedBuffer,
        ),
        callback: PreloadCallback(
          onAdPreloaded: (_, __) => refresh(),
          onAdsExhausted: (_) => refresh(),
          onAdFailedToPreload: (_, error) {
            debugPrint('Rewarded ad failed to load: $error');
            refresh();
          },
        ),
      );

  /// Checks whether a reward video is waiting. Unused ones can expire offline.
  Future<void> refresh() async {
    if (!isReady.value) return;
    try {
      rewardedReady.value =
          await RewardedAdPreloader.isAdAvailable(AdConfig.rewardedId);
    } catch (e) {
      debugPrint('Could not check for a rewarded ad: $e');
    }
  }

  /// Plays a reward video. Completes with true only if the reward was earned.
  Future<bool> showRewarded() async {
    if (!isReady.value) return false;
    RewardedAd? ad;
    try {
      ad = await RewardedAdPreloader.pollAd(AdConfig.rewardedId);
    } catch (e) {
      debugPrint('Rewarded ad unavailable: $e');
    }
    unawaited(refresh());
    if (ad == null) return false;

    var earned = false;
    final closed = Completer<bool>();
    void finish(Ad ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete(earned);
      refresh();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    try {
      await ad.show(onUserEarnedReward: (_, __) => earned = true);
    } catch (e) {
      debugPrint('Rewarded ad failed to show: $e');
      finish(ad);
    }
    return closed.future;
  }
}
