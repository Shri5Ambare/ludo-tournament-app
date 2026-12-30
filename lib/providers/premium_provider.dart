// lib/providers/premium_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Premium lets a player use their own sounds. It is earned with reward
/// videos, because Google Play can't take payments for a developer in Nepal.
final premiumProvider =
    StateNotifierProvider<PremiumNotifier, PremiumState>((ref) => PremiumNotifier());

class PremiumState {
  final DateTime? until;
  final int watched; // videos towards the next pass
  const PremiumState({this.until, this.watched = 0});

  bool isActive([DateTime? now]) => until?.isAfter(now ?? DateTime.now()) ?? false;

  /// Days left, counting a part of a day as one.
  int daysLeft([DateTime? now]) {
    final at = now ?? DateTime.now();
    return isActive(at) ? (until!.difference(at).inMinutes / (24 * 60)).ceil() : 0;
  }
}

class PremiumNotifier extends StateNotifier<PremiumState> {
  static const int videos = 3;
  static const Duration length = Duration(days: 7);
  final DateTime Function() _now;

  PremiumNotifier({DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const PremiumState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = PremiumState(
      until: DateTime.tryParse(prefs.getString('premiumUntil') ?? ''),
      watched: prefs.getInt('premiumVideos') ?? 0,
    );
  }

  /// Counts one finished video. True when it completes a pass, which adds to
  /// any time that is left.
  Future<bool> videoWatched() async {
    final now = _now();
    final done = state.watched + 1 >= videos;
    final from = state.isActive(now) ? state.until! : now;
    state = PremiumState(
      until: done ? from.add(length) : state.until,
      watched: done ? 0 : state.watched + 1,
    );
    final saved = state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('premiumVideos', saved.watched);
    if (done) await prefs.setString('premiumUntil', saved.until!.toIso8601String());
    return done;
  }
}
