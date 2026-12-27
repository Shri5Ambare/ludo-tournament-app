// lib/screens/home/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/ui/pawn.dart';
import '../../widgets/ui/weave.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.table,
        body: Column(children: [
          const WeaveBand(height: 42),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Pawn(color: AppColors.redPlayer, size: 64),
                Pawn(color: AppColors.bluePlayer, size: 64),
                Pawn(color: AppColors.yellowPlayer, size: 64),
                Pawn(color: AppColors.greenPlayer, size: 64),
              ]),
              const SizedBox(height: 16),
              Text('Ludo\nTournament',
                  textAlign: TextAlign.center,
                  style: AppType.display(fontSize: 48, color: AppColors.cotton, height: 1.05)),
            ]),
          ),
          const WeaveBand(height: 42),
        ]),
      );
}
