import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/saved_game_provider.dart';
import '../../widgets/ui/tap.dart';

/// Opens a game. Carries on if the match with this [key] is the unfinished one;
/// otherwise asks before an unfinished game is replaced. [setUp] runs only once
/// the player has agreed, and may return null to call it off.
Future<void> openMatch(BuildContext context, WidgetRef ref,
    Map<String, dynamic>? Function() setUp, {String? key}) async {
  final saved = ref.read(savedGameProvider);
  if (saved != null && key != null && saved.key == key) {
    context.push('/game', extra: saved.resumeConfig);
    return;
  }
  if (saved != null) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('You have an unfinished game')),
        content: Text(tr(saved.config['isChallenge'] == true
            ? 'Starting a new one ends it, and you get only one try at a challenge.'
            : 'Starting a new one ends it.')),
        actions: [
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, false)),
              child: Text(tr('Keep it'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.primary))),
          TextButton(
              onPressed: withTap(ctx, () => Navigator.pop(ctx, true)),
              child: Text(tr('Start new'),
                  style: AppType.body(fontWeight: FontWeight.w600, color: AppColors.error))),
        ],
      ),
    );
    if (replace != true || !context.mounted) return;
  }
  final config = setUp();
  if (config == null) return;
  ref.read(savedGameProvider.notifier).clear();
  context.push('/game', extra: config);
}
