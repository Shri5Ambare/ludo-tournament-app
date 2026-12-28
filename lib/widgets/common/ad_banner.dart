// lib/widgets/common/ad_banner.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../core/ads/ad_config.dart';
import '../../core/ads/ad_service.dart';

/// A banner ad that takes no space until an ad has loaded.
class AdBanner extends ConsumerStatefulWidget {
  final EdgeInsets padding;
  const AdBanner({super.key, this.padding = EdgeInsets.zero});

  @override
  ConsumerState<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends ConsumerState<AdBanner> {
  static const Duration _retryEvery = Duration(minutes: 1);

  late final AdService _ads = ref.read(adServiceProvider);
  late final ValueNotifier<bool> _isReady;
  AppLifecycleListener? _lifecycle;
  Timer? _retryTimer;
  BannerAd? _ad;
  bool _isLoaded = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _isReady = _ads.isReady;
    _isReady.addListener(_load);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    if (AdService.isSupported) {
      // Picks up a connection that comes back after an offline start
      _lifecycle = AppLifecycleListener(onResume: _retry);
      _retryTimer = Timer.periodic(_retryEvery, (_) => _retry());
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _retryTimer?.cancel();
    _isReady.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  void _retry() {
    // Only on the screen being looked at, so a consent question never appears
    // over a game
    if (!mounted || _isLoaded || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _ads.retryIfOffline();
    _load();
  }

  Future<void> _load() async {
    if (!mounted || !_isReady.value || _requested) return;
    _requested = true;
    final width = MediaQuery.sizeOf(context).width - widget.padding.horizontal;
    // The tall banner would push the buttons off a short screen
    final short = MediaQuery.sizeOf(context).height < 750;
    final AdSize? size = short
        ? AdSize.banner
        : await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width.truncate());
    if (!mounted) return;
    if (size == null) {
      _requested = false;
      return;
    }

    final ad = BannerAd(
      adUnitId: AdConfig.bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _isLoaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner failed to load: $error');
          ad.dispose();
          _ad = null;
          _requested = false; // Tried again by _retry
        },
      ),
    );
    _ad = ad;
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_isLoaded || ad == null) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
