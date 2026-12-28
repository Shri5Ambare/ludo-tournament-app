import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/ads/ad_service.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'models/player_profile.dart';
import 'models/tournament_model.dart';
import 'providers/cup_provider.dart';
import 'providers/daily_gift_provider.dart';
import 'providers/missions_provider.dart';
import 'providers/profile_provider.dart';
import 'services/stats_service.dart';
import 'services/supabase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Hive
  await Hive.initFlutter();
  Hive.registerAdapter(PlayerProfileAdapter());
  Hive.registerAdapter(TournamentModelAdapter());
  await Hive.openBox<PlayerProfile>('profiles');
  await Hive.openBox<TournamentModel>('tournaments');
  await Hive.openBox('settings');

  if (AppConstants.onlineEnabled) {
    await Supabase.initialize(
      url: kSupabaseUrl,
      anonKey: kSupabaseAnonKey,
      realtimeClientOptions: const RealtimeClientOptions(
        eventsPerSecond: 40,
      ),
    );
  }

  final container = ProviderContainer();
  // A phone often keeps the app open overnight
  AppLifecycleListener(onResume: () {
    container.read(missionsProvider.notifier).refresh();
    container.read(cupProvider.notifier).refresh();
    container.read(freeCoinsProvider.notifier).refresh();
    container.read(giftWaitingProvider.notifier).refresh();
  });
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const LudoTournamentApp(),
    ),
  );

  // After runApp: the consent form needs the app on screen, and ads must never
  // delay startup.
  final ads = container.read(adServiceProvider);
  ads.consentFree.addListener(() => container
      .read(statsProvider)
      .start(consentFree: ads.consentFree.value));
  unawaited(ads.initialize());
}

class LudoTournamentApp extends ConsumerWidget {
  const LudoTournamentApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Ludo Tournament',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      routerConfig: router,
    );
  }
}
