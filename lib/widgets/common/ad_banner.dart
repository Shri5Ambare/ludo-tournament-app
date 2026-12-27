// lib/widgets/common/ad_banner.dart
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
  late final ValueNotifier<bool> _isReady;
  BannerAd? _ad;
  bool _isLoaded = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _isReady = ref.read(adServiceProvider).isReady;
    _isReady.addListener(_load);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _isReady.removeListener(_load);
    _ad?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || !_isReady.value || _requested) return;
    _requested = true;
    final width = MediaQuery.sizeOf(context).width - widget.padding.horizontal;
    final size =
        await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width.truncate());
    if (!mounted || size == null) return;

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
