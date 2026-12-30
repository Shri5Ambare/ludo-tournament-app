// lib/screens/home/daily_reward_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/daily_gift_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/audio_service.dart';
import '../../services/stats_service.dart';
import '../../widgets/common/reward_ad_button.dart';
import '../../widgets/ui/controls.dart';

/// Works out which gift is due. Missing a day starts the week again.
class DailyGift {
  static const List<int> coins = [50, 75, 100, 125, 150, 200, 500];

  static DateTime dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);

  /// Days already claimed in the current week, 0 to 7.
  static int claimedDays(int streak, DateTime? last, DateTime now) {
    if (last == null) return 0;
    final gap = dayOf(now).difference(dayOf(last)).inDays;
    if (gap == 0) return streak;
    return gap == 1 && streak < coins.length ? streak : 0;
  }

  /// A streak that can still be rescued: exactly one day was missed.
  static int rescuable(int streak, DateTime? last, DateTime now) {
    if (last == null || streak >= coins.length) return 0;
    return dayOf(now).difference(dayOf(last)).inDays == 2 ? streak : 0;
  }
}

class DailyRewardScreen extends ConsumerStatefulWidget {
  const DailyRewardScreen({super.key});
  @override
  ConsumerState<DailyRewardScreen> createState() => _DailyRewardScreenState();
}

class _DailyRewardScreenState extends ConsumerState<DailyRewardScreen> {
  int _claimed = 0;
  bool _openedToday = true;
  bool _loading = true;
  int _rescuable = 0;
  int _toDouble = 0; // today's gift, until it has been doubled

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString('lastClaimDate') ?? '');
    final now = DateTime.now();
    if (!mounted) return;
    setState(() {
      final streak = prefs.getInt('loginStreak') ?? 0;
      _claimed = DailyGift.claimedDays(streak, last, now);
      _rescuable = DailyGift.rescuable(streak, last, now);
      _openedToday = last != null && DailyGift.dayOf(last) == DailyGift.dayOf(now);
      _loading = false;
    });
  }

  Future<void> _claim() async {
    if (_openedToday) return;
    final coins = DailyGift.coins[_claimed];
    setState(() {
      _openedToday = true;
      _claimed++;
      _rescuable = 0;
      _toDouble = coins;
    });
    ref.read(audioServiceProvider).playCoins();
    ref.read(profileProvider.notifier).addCoins(coins);
    ref.read(statsProvider).log('daily_gift', {'day': _claimed});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastClaimDate', DateTime.now().toIso8601String().substring(0, 10));
    await prefs.setInt('loginStreak', _claimed);
    if (mounted) ref.read(giftWaitingProvider.notifier).refresh();
  }

  Future<void> _rescue() async {
    final streak = _rescuable;
    setState(() {
      _claimed = streak;
      _rescuable = 0;
    });
    // Count the missed day as opened, so today's gift is the next one
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastClaimDate', yesterday.toIso8601String().substring(0, 10));
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(profileProvider.select((p) => p.coins));
    return PageFrame(
      title: 'Daily gift',
      actions: [CoinCount(coins), const SizedBox(width: 20)],
      bottom: _loading
          ? null
          : BlockButton.text(
              _openedToday ? 'Come back tomorrow' : tr('Take {n} coins', {'n': DailyGift.coins[_claimed]}),
              onPressed: _openedToday ? null : _claim),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
        Text(tr('Open the app seven days in a row and the gift grows each day. Miss a day and it starts again.'),
            style: AppType.body(fontSize: 17, color: AppColors.inkSoft, height: 1.4)),
        const SizedBox(height: 16),
        if (_rescuable > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: RewardAdButton(
              place: 'streak_rescue',
              label: tr('Watch an ad to keep your {n}-day streak', {'n': _rescuable}),
              onEarned: _rescue,
            ),
          ),
        for (var i = 0; i < DailyGift.coins.length; i++) _day(i),
        if (_toDouble > 0)
          RewardAdButton(
            place: 'gift_double',
            label: tr('Watch an ad for {n} more', {'n': _toDouble}),
            onEarned: () {
              ref.read(profileProvider.notifier).addCoins(_toDouble);
              setState(() => _toDouble = 0);
            },
          ),
      ]),
    );
  }

  Widget _day(int i) {
    final done = i < _claimed;
    final today = i == _claimed && !_openedToday;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: today ? AppColors.table : done ? AppColors.lightCard : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Expanded(
          child: Text(tr(today ? 'Day {n}, today' : 'Day {n}', {'n': i + 1}),
              style: AppType.body(
                  fontSize: 17,
                  fontWeight: today ? FontWeight.w800 : FontWeight.w400,
                  color: today ? AppColors.cotton : AppColors.ink)),
        ),
        if (done)
          Icon(Icons.check_rounded, color: AppColors.success, semanticLabel: tr('Collected'))
        else
          CoinCount(DailyGift.coins[i], color: today ? AppColors.cotton : AppColors.ink),
      ]),
    );
  }
}
