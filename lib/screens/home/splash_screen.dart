import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n/words.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/ui/controls.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/weave.dart';

/// Shows the name for a moment. The first time, it asks for a language.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _choosing = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final prefs = await SharedPreferences.getInstance();
    final chosen = prefs.getString(SettingsNotifier.languageKey) != null;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    chosen ? context.go('/home') : setState(() => _choosing = true);
  }

  Future<void> _choose(String language) async {
    await ref.read(settingsProvider.notifier).setLanguage(language);
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.table,
        body: Column(children: [
          const WeaveBand(height: 42),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                child: Column(children: [
                  const FittedBox(
                    child: Row(children: [
                      Pawn(color: AppColors.redPlayer, size: 64),
                      Pawn(color: AppColors.bluePlayer, size: 64),
                      Pawn(color: AppColors.yellowPlayer, size: 64),
                      Pawn(color: AppColors.greenPlayer, size: 64),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  FittedBox(
                    child: Text('${tr('Ludo')}\n${tr('Tournament')}',
                        textAlign: TextAlign.center,
                        style: AppType.display(
                            fontSize: 48, color: AppColors.cotton, height: 1.15)),
                  ),
                  if (_choosing) ...[
                    const SizedBox(height: 40),
                    BlockButton.text('नेपाली', onPressed: () => _choose(Words.nepali)),
                    const SizedBox(height: 12),
                    BlockButton.text('English',
                        color: AppColors.cotton, onPressed: () => _choose(Words.english)),
                  ],
                ]),
              ),
            ),
          ),
          const WeaveBand(height: 42),
        ]),
      );
}
