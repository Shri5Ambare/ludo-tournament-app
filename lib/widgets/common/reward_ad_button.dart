// lib/widgets/common/reward_ad_button.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/words.dart';
import '../../core/ads/ad_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/audio_service.dart';
import '../../services/stats_service.dart';
import '../ui/controls.dart';

/// Offers a reward video. Hidden while no ad is available, so it never
/// promises something that can't happen.
class RewardAdButton extends ConsumerStatefulWidget {
  final String place; // where it was offered, for the statistics
  final String label;
  final String? detail;
  final VoidCallback onEarned; // called only if the video was watched
  final EdgeInsets padding;
  const RewardAdButton({
    super.key,
    required this.place,
    required this.label,
    required this.onEarned,
    this.detail,
    this.padding = const EdgeInsets.only(top: 12),
  });

  @override
  ConsumerState<RewardAdButton> createState() => _RewardAdButtonState();
}

class _RewardAdButtonState extends ConsumerState<RewardAdButton> {
  late final AdService _ads = ref.read(adServiceProvider)..refresh();
  bool _playing = false;

  Future<void> _watch() async {
    if (_playing) return;
    _playing = true;
    final earned = await _ads.showRewarded();
    _playing = false;
    if (!mounted) return;
    ref.read(statsProvider).log(
        'reward_ad', {'place': widget.place, 'finished': earned ? 'yes' : 'no'});
    if (!earned) return;
    ref.read(audioServiceProvider).playCoins();
    widget.onEarned();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: _ads.rewardedReady,
        builder: (_, ready, __) => !ready
            ? const SizedBox.shrink()
            : Padding(
                padding: widget.padding,
                child: BlockButton(
                  color: Colors.white,
                  onPressed: _watch,
                  child: Row(children: [
                    const Icon(Icons.play_circle_fill_rounded, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr(widget.label),
                              style: AppType.body(
                                  fontSize: 17, height: 1.25, fontWeight: FontWeight.w800)),
                          if (widget.detail != null)
                            Text(tr(widget.detail!),
                                style: AppType.body(fontSize: 14, height: 1.25)),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
      );
}
