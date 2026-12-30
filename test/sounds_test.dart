import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';
import 'package:ludo_tournament_app/core/theme/app_theme.dart';
import 'package:ludo_tournament_app/models/sound_event.dart';
import 'package:ludo_tournament_app/providers/premium_provider.dart';
import 'package:ludo_tournament_app/providers/sounds_provider.dart';
import 'package:ludo_tournament_app/screens/settings/sounds_screen.dart';
import 'package:ludo_tournament_app/services/audio_service.dart';
import 'package:ludo_tournament_app/services/sound_file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens_test.dart' show FakeAds, FakeAudio;

class FakeFiles extends SoundFileService {
  Object next = const OwnSound('/private/cut_1', 'goat.mp3');
  final deleted = <String>[];
  @override
  Future<OwnSound?> choose(SoundEvent event) async =>
      next is SoundFileProblem ? throw next : next as OwnSound;
  @override
  Future<void> delete(OwnSound sound) async => deleted.add(sound.path);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 20));

  test('three videos give seven days, and more videos add to them', () async {
    var now = DateTime(2027, 1, 10, 9);
    final premium = PremiumNotifier(now: () => now);
    await wait();
    expect(await premium.videoWatched(), isFalse);
    expect(await premium.videoWatched(), isFalse);
    expect(premium.state.isActive(now), isFalse);
    expect(await premium.videoWatched(), isTrue);
    expect(premium.state.daysLeft(now), 7);
    expect(premium.state.watched, 0);

    // Still there after the app is closed
    final again = PremiumNotifier(now: () => now);
    await wait();
    expect(again.state.daysLeft(now), 7);

    now = now.add(const Duration(days: 5));
    for (var i = 0; i < 3; i++) {
      await again.videoWatched();
    }
    expect(again.state.daysLeft(now), 9);
    now = now.add(const Duration(days: 9));
    expect(again.state.isActive(now), isFalse);
    expect(again.state.daysLeft(now), 0);
  });

  test('choices are kept, and replaced files are removed', () async {
    final files = FakeFiles();
    ProviderContainer open() {
      final c = ProviderContainer(
          overrides: [soundFileServiceProvider.overrideWithValue(files)]);
      addTearDown(c.dispose);
      c.read(soundsProvider);
      return c;
    }

    final first = open().read(soundsProvider.notifier);
    await wait();
    const goat = OwnSound('/private/cut_1', 'goat.mp3');
    await first.set(SoundEvent.cut, goat);
    await first.set(SoundEvent.tap, const NoSound());
    await first.set(SoundEvent.win, const BuiltInSound('pick_steel_drum'));

    final later = open();
    await wait();
    expect(later.read(soundsProvider), {
      SoundEvent.cut: goat,
      SoundEvent.tap: const NoSound(),
      SoundEvent.win: const BuiltInSound('pick_steel_drum'),
    });
    await later.read(soundsProvider.notifier).set(SoundEvent.win, null);
    expect(files.deleted, isEmpty);
    await later.read(soundsProvider.notifier).set(SoundEvent.cut, const OwnSound('/private/cut_2', 'b.mp3'));
    expect(files.deleted, ['/private/cut_1']);
    await later.read(soundsProvider.notifier).reset();
    expect(files.deleted, ['/private/cut_1', '/private/cut_2']);
    expect(later.read(soundsProvider), isEmpty);
  });

  test('the player gets the sound they chose', () async {
    final opened = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channels = [
      MethodChannel('xyz.luan/audioplayers'),
      MethodChannel('xyz.luan/audioplayers.global'),
    ];
    for (final c in channels) {
      messenger.setMockMethodCallHandler(c, (call) async {
        if (call.method == 'setSourceUrl') opened.add('${(call.arguments as Map)['url']}');
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(c, null));
    }
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => '/tmp/ludo_sounds_test');

    Future<String?> played(AudioService audio, SoundEvent event) async {
      opened.clear();
      switch (event) {
        case SoundEvent.cut:
          audio.playTokenCut();
        default:
          audio.playTap();
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
      return opened.isEmpty ? null : opened.last.split('/').last;
    }

    const goat = OwnSound('/private/goat', 'goat.mp3');
    AudioService service({SoundChoice? cut, bool premium = false}) => AudioService()
      ..vibrationEnabled = false
      ..premium = PremiumState(
          until: premium ? DateTime.now().add(const Duration(days: 1)) : null)
      ..choices = {if (cut != null) SoundEvent.cut: cut};

    expect(await played(service(), SoundEvent.cut), 'token_cut.wav');
    expect(await played(service(cut: const BuiltInSound('pick_glass')), SoundEvent.cut), 'pick_glass.wav');
    expect(await played(service(cut: const NoSound()), SoundEvent.cut), isNull);
    expect(await played(service(cut: const NoSound()), SoundEvent.tap), 'button_tap.wav');
    expect(await played(service(cut: goat, premium: true), SoundEvent.cut), 'goat');
    expect(await played(service(cut: goat), SoundEvent.cut), 'token_cut.wav',
        reason: 'own sounds rest without Premium');
    expect(
        await played(service(cut: goat, premium: true)..soundEnabled = false, SoundEvent.cut), isNull);
  });

  test("Android's answers are understood", () async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Object? answer = {'path': '/private/tap_1', 'name': 'a.mp3'};
    messenger.setMockMethodCallHandler(SoundFileService.channel, (c) async {
      expect(c.arguments, {'event': 'tap', 'maxBytes': SoundFileService.maxBytes});
      final a = answer;
      if (a is PlatformException) throw a;
      return answer;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SoundFileService.channel, null));
    final files = SoundFileService();
    expect(await files.choose(SoundEvent.tap), const OwnSound('/private/tap_1', 'a.mp3'));
    answer = null;
    expect(await files.choose(SoundEvent.tap), isNull);
    for (final (code, problem) in [
      ('too_big', SoundFileProblem.tooBig),
      ('not_sound', SoundFileProblem.notSound),
      ('unreadable', SoundFileProblem.unreadable),
    ]) {
      answer = PlatformException(code: code);
      await expectLater(files.choose(SoundEvent.tap), throwsA(problem));
    }
  });

  testWidgets('own sounds unlock after three videos', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final files = FakeFiles();
    final ads = FakeAds();
    final c = ProviderContainer(overrides: [
      audioServiceProvider.overrideWithValue(FakeAudio()),
      adServiceProvider.overrideWithValue(ads),
      soundFileServiceProvider.overrideWithValue(files),
    ]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(theme: AppTheme.theme, home: const SoundsScreen())));
    await tester.pumpAndSettle();

    Future<void> openCut() async {
      final row = find.text('Cutting a pawn');
      await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    Future<void> addOwn() async {
      await tester.tap(find.text('Add your own sound'));
      await tester.pumpAndSettle();
    }

    await openCut();
    await addOwn();
    expect(c.read(soundsProvider), isEmpty, reason: 'locked without Premium');
    await tester.tap(find.text('Steel drum'));
    await tester.pumpAndSettle();
    expect(c.read(soundsProvider)[SoundEvent.cut], const BuiltInSound('pick_steel_drum'));
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    ads.watchToTheEnd = false;
    await tester.tap(find.text('Watch an ad'));
    await tester.pumpAndSettle();
    expect(c.read(premiumProvider).watched, 0, reason: 'closed too early');
    ads.watchToTheEnd = true;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Watch an ad'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Your own sounds are on. 7 days left.'), findsOneWidget);

    await openCut();
    files.next = SoundFileProblem.tooBig;
    await addOwn();
    expect(find.text('That file is over 10 MB. Choose a shorter sound.'), findsOneWidget);
    files.next = const OwnSound('/private/cut_1', 'goat.mp3');
    await addOwn();
    expect(c.read(soundsProvider)[SoundEvent.cut], files.next);
    expect(find.text('goat.mp3'), findsWidgets);
  });
}
