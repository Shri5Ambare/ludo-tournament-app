import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/providers/settings_provider.dart';
import 'package:ludo_tournament_app/screens/settings/settings_screen.dart';
import 'package:ludo_tournament_app/services/stats_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds;

class FakeStats extends StatsService {
  int connections = 0;
  bool configured = true;
  bool? switchedOn;
  final sent = <String>[];

  @override
  Future<void> connect() async {
    connections++;
    if (!configured) throw StateError('no google-services.json');
    use(
      send: (name, _) async => sent.add(name),
      turnOn: (on) async => switchedOn = on,
    );
  }
}

void main() {
  late FakeStats stats;
  late ProviderContainer container;

  Future<void> open([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    stats = FakeStats();
    container = ProviderContainer(overrides: [
      statsProvider.overrideWithValue(stats),
      adServiceProvider.overrideWithValue(FakeAds()),
    ]);
    addTearDown(container.dispose);
    container.read(settingsProvider);
    await Future<void>.delayed(Duration.zero);
  }

  test('nothing is connected or sent where consent is needed', () async {
    await open();
    await stats.start(consentFree: false);
    stats.log('game_finished');
    expect(stats.connections, 0);
    expect(stats.sent, isEmpty);
    expect(stats.available.value, isFalse);
  });

  test('without a Firebase project the game carries on', () async {
    await open();
    stats.configured = false;
    await stats.start(consentFree: true);
    stats.log('game_finished');
    expect(stats.available.value, isFalse);
  });

  test('counts once allowed, and stops when consent becomes needed', () async {
    await open();
    await stats.start(consentFree: true);
    stats.log('game_finished');
    expect(stats.switchedOn, isTrue);
    await stats.start(consentFree: false);
    stats.log('mission_done');
    expect(stats.switchedOn, isFalse);
    expect(stats.sent, ['game_finished']);
  });

  test('an earlier choice to opt out is kept', () async {
    await open({'shareStats': false});
    await stats.start(consentFree: true);
    stats.log('game_finished');
    expect(stats.switchedOn, isFalse);
    expect(stats.sent, isEmpty);
  });

  test('test builds never send anything', () async {
    final real = StatsService();
    await real.setWanted(true);
    await real.start(consentFree: true);
    expect(real.isOn, isFalse);
  });

  testWidgets('the switch shows only when there is something to switch', (tester) async {
    tester.view.physicalSize = const Size(412, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(open);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const MaterialApp(home: SettingsScreen())));
    final label = find.text('Share anonymous play statistics');
    expect(label, findsNothing);
    await stats.start(consentFree: true);
    await tester.pump();
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(stats.switchedOn, isFalse);
    expect((await SharedPreferences.getInstance()).getBool('shareStats'), isFalse);
  });
}
