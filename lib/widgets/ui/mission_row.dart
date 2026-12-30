import 'package:flutter/material.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/missions_provider.dart';
import 'controls.dart';
import 'tap.dart';

/// One mission with how far along it is.
class MissionRow extends StatelessWidget {
  final MissionProgress progress;
  final VoidCallback? onSwap; // set while the player is choosing one to change
  final bool onTable; // on the dark result screen rather than a page
  const MissionRow(this.progress, {super.key, this.onSwap, this.onTable = false});

  @override
  Widget build(BuildContext context) {
    final MissionProgress(:mission, :count, :done) = progress;
    final ink = onTable ? AppColors.cotton : AppColors.ink;
    final box = BorderRadius.circular(12);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: onTable
            ? AppColors.tableRaised
            : done
                ? AppColors.lightCard
                : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: box,
          side: onSwap == null
              ? BorderSide.none
              : const BorderSide(color: AppColors.marigold, width: 3),
        ),
        child: InkWell(
          borderRadius: box,
          enableFeedback: false,
          onTap: withTap(context, onSwap),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text(tr(mission.text),
                      style: AppType.body(
                          fontSize: 17, height: 1.3, fontWeight: FontWeight.w600, color: ink)),
                ),
                const SizedBox(width: 12),
                if (onSwap != null)
                  Icon(Icons.swap_horiz_rounded, color: AppColors.marigoldDeep, semanticLabel: tr('Change'))
                else if (done) ...[
                  Icon(Icons.check_rounded,
                      color: onTable ? AppColors.marigold : AppColors.success, semanticLabel: tr('Done')),
                  const SizedBox(width: 6),
                  if (onTable) CoinCount(mission.coins, color: ink),
                ] else
                  CoinCount(mission.coins, color: ink),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: count / mission.goal,
                      minHeight: 10,
                      color: AppColors.marigold,
                      backgroundColor: onTable ? AppColors.tableDeep : AppColors.cottonEdge,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(tr('{n} of {all}', {'n': count, 'all': mission.goal}),
                    style: AppType.body(
                        fontSize: 15,
                        height: 1.2,
                        color: onTable ? const Color(0xFFB9D3D2) : AppColors.inkSoft)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
