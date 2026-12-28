import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/game_calendar.dart';

/// Whether today's gift is still waiting.
final giftWaitingProvider =
    StateNotifierProvider<GiftWaitingNotifier, bool>((ref) => GiftWaitingNotifier());

class GiftWaitingNotifier extends StateNotifier<bool> {
  GiftWaitingNotifier() : super(false) {
    refresh();
  }

  Future<void> refresh() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      state = prefs.getString('lastClaimDate') != GameCalendar.day(DateTime.now());
    }
  }
}
