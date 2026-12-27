// lib/screens/home/leaderboard_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../services/supabase_service.dart';
import '../../widgets/common/ad_banner.dart';
import '../../widgets/ui/controls.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  late Future<List<LeaderboardEntry>> _leaders = _fetch();

  Future<List<LeaderboardEntry>> _fetch() => ref
      .read(supabaseServiceProvider)
      .fetchGlobalLeaderboard()
      .timeout(const Duration(seconds: 8), onTimeout: () => const []);

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Leaders',
        bottom: const AdBanner(),
        child: FutureBuilder(
          future: _leaders,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final leaders = snap.data ?? const <LeaderboardEntry>[];
            return leaders.isEmpty ? _empty() : _list(leaders);
          },
        ),
      );

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('No scores to show',
                textAlign: TextAlign.center, style: AppType.display(fontSize: 26)),
            const SizedBox(height: 8),
            Text("The online scores can't be reached right now. Check your connection, then load again.",
                textAlign: TextAlign.center,
                style: AppType.body(fontSize: 17, color: AppColors.inkSoft)),
            const SizedBox(height: 20),
            BlockButton.text('Load again', onPressed: () => setState(() => _leaders = _fetch())),
          ]),
        ),
      );

  Widget _list(List<LeaderboardEntry> leaders) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        itemCount: leaders.length,
        separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.cottonEdge),
        itemBuilder: (_, i) {
          final e = leaders[i];
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              SizedBox(
                width: 48,
                child: Text('${e.rank}',
                    style: AppType.display(
                        fontSize: 28,
                        color: e.rank <= 3 ? AppColors.marigoldDeep : AppColors.inkSoft)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(fontSize: 18, fontWeight: FontWeight.w600)),
                  Text('Level ${e.level}',
                      style: AppType.body(fontSize: 15, color: AppColors.inkSoft)),
                ]),
              ),
              Text('${e.wins} won', style: AppType.body(fontSize: 17, fontWeight: FontWeight.w800)),
            ]),
          );
        },
      );
}
