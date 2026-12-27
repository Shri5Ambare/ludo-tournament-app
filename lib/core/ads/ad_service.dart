// lib/core/ads/ad_service.dart
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_config.dart';
import 'interstitial_policy.dart';

final adServiceProvider = Provider<AdService>((ref) => AdService());

/// AdMob consent, setup and full-screen ads. Ads run on Android only; on other
/// platforms every method does nothing.
class AdService {
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// AdMob stops honouring a loaded ad after an hour.
  static const Duration _maxAdAge = Duration(minutes: 55);

  /// True once consent allows ads and the SDK has started.
  final ValueNotifier<bool> isReady = ValueNotifier(false);
  final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  final InterstitialPolicy _policy = InterstitialPolicy();
  InterstitialAd? _interstitial;
  DateTime? _loadedAt;
  bool _isLoading = false;
  bool _isStarting = false;

  /// Asks for consent where the law requires it, then starts the ads SDK.
  Future<void> initialize() async {
    if (!isSupported) return;
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => ConsentForm.loadAndShowConsentFormIfRequired((_) => _start()),
        (error) {
          debugPrint('Ad consent update failed: ${error.message}');
          _start(); // Consent from an earlier session may still be valid
        },
      );
    } catch (e) {
      debugPrint('Ads unavailable: $e');
    }
  }

  Future<void> _start() async {
    try {
      final info = ConsentInformation.instance;
      privacyOptionsRequired.value =
          await info.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
      if (isReady.value || _isStarting || !await info.canRequestAds()) return;
      _isStarting = true;
      await MobileAds.instance.updateRequestConfiguration(
        RequestConfiguration(maxAdContentRating: MaxAdContentRating.pg),
      );
      await MobileAds.instance.initialize();
      isReady.value = true;
      preloadInterstitial();
    } catch (e) {
      debugPrint('Ads failed to start: $e');
    } finally {
      _isStarting = false;
    }
  }

  void showPrivacyOptions() =>
      ConsentForm.showPrivacyOptionsForm((_) => _start());

  /// Loads the next full-screen ad if there isn't a fresh one waiting.
  void preloadInterstitial() {
    if (!isReady.value || _isLoading) return;
    final loadedAt = _loadedAt;
    if (_interstitial != null && loadedAt != null) {
      if (DateTime.now().difference(loadedAt) < _maxAdAge) return;
      _interstitial!.dispose();
      _interstitial = null;
    }

    _isLoading = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _interstitial = ad;
          _loadedAt = DateTime.now();
        },
        onAdFailedToLoad: (error) {
          _isLoading = false; // Tried again when the next game starts
          debugPrint('Interstitial failed to load: $error');
        },
      ),
    );
  }

  /// Shows a full-screen ad if one is loaded and allowed. Completes when the
  /// player closes it, or straight away when there is nothing to show.
  Future<void> showInterstitialAfterGame() async {
    _policy.onGameFinished();
    final ad = _interstitial;
    final loadedAt = _loadedAt;
    if (ad == null || loadedAt == null || !_policy.canShow) return;
    if (DateTime.now().difference(loadedAt) >= _maxAdAge) {
      preloadInterstitial();
      return;
    }

    _interstitial = null;
    final closed = Completer<void>();
    void finish(Ad ad) {
      ad.dispose();
      if (!closed.isCompleted) closed.complete();
      preloadInterstitial();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _policy.onAdShown(),
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    try {
      await ad.show();
    } catch (e) {
      debugPrint('Interstitial failed to show: $e');
      finish(ad);
    }
    return closed.future;
  }
}
