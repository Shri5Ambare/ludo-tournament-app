// lib/services/audio_service.dart
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sound_event.dart';
import '../providers/premium_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sounds_provider.dart';
import 'haptics.dart';

final audioServiceProvider = Provider<AudioService>((ref) {
  final audio = AudioService();
  ref.listen(settingsProvider, (_, s) {
    audio.soundEnabled = s.soundEnabled;
    audio.vibrationEnabled = s.vibrationEnabled;
  }, fireImmediately: true);
  ref.listen(soundsProvider, (_, s) => audio.choices = s, fireImmediately: true);
  ref.listen(premiumProvider, (_, p) => audio.premium = p, fireImmediately: true);
  ref.onDispose(audio.dispose);
  return audio;
});

/// Game sounds and vibration, both following the player's settings.
///
/// Everyone's moves can be heard, but the phone vibrates only for what happens
/// to the people holding it ([felt]), not for every bot's turn.
class AudioService {
  final Haptics _haptics;
  final Map<String, Future<AudioPlayer>> _players = {};
  final Map<String, Timer> _stops = {}; // end a player's own long file
  Future<void>? _ready;

  bool soundEnabled = true;
  bool vibrationEnabled = true;
  PremiumState premium = const PremiumState();
  Map<SoundEvent, SoundChoice> choices = const {};

  AudioService({Haptics? haptics}) : _haptics = haptics ?? Haptics();

  // ── Buttons ───────────────────────────────────────────────────────────────

  Future<void> playTap() => _play(SoundEvent.tap, 'button_tap', Buzz.tap);

  // ── The game ──────────────────────────────────────────────────────────────

  Future<void> playYourTurn() => _play(SoundEvent.yourTurn, 'your_turn', Buzz.yourTurn);

  Future<void> playDiceRoll({bool fast = false, bool felt = true}) =>
      _play(SoundEvent.roll, fast ? 'dice_roll_fast' : 'dice_roll', felt ? Buzz.roll : null);

  Future<void> playDiceThrow() => _play(SoundEvent.roll, 'dice_throw', Buzz.throwDie);

  /// The die has stopped on something other than a six. Felt, not heard.
  void playDieLanded() => _buzz(Buzz.land);
  Future<void> playSix() => _play(SoundEvent.six, 'dice_six', Buzz.six);
  Future<void> playNoMove() => _play(SoundEvent.noMove, 'no_move', Buzz.noMove);

  /// One wooden tap per square, timed to match Motion.hop.
  Future<void> playHops(int count, {bool fast = false, bool felt = true}) => _play(
      SoundEvent.move,
      '${fast ? 'hop_fast' : 'hop'}_${count.clamp(1, 6)}',
      felt ? Buzz.hops(count) : null);

  Future<void> playPawnOut({bool felt = true}) =>
      _play(SoundEvent.pawnOut, 'pawn_out', felt ? Buzz.pawnOut : null);
  Future<void> playTokenCut({bool felt = true}) =>
      _play(SoundEvent.cut, 'token_cut', felt ? Buzz.cut : null);
  Future<void> playTokenHome({bool felt = true}) =>
      _play(SoundEvent.home, 'token_home', felt ? Buzz.home : null);

  /// The first cut opens a player's home lane, where the rules ask for one.
  Future<void> playGateOpen({bool felt = true}) =>
      _play(SoundEvent.gateOpen, 'gate_open', felt ? Buzz.gateOpen : null);

  /// A pawn walks past its home lane while that is still shut.
  Future<void> playGateShut({bool felt = true}) =>
      _play(SoundEvent.noMove, 'gate_shut', felt ? Buzz.noMove : null);

  /// Each of the last seconds of a turn.
  Future<void> playClock() => _play(SoundEvent.clock, 'clock_tick', Buzz.clock);

  Future<void> playWin() => _play(SoundEvent.win, 'game_win', Buzz.win);

  /// The game is over and somebody else won it.
  Future<void> playGameEnd() => _play(SoundEvent.gameEnd, 'game_end', Buzz.gameEnd);

  // ── Rewards ───────────────────────────────────────────────────────────────

  Future<void> playCoins() => _play(SoundEvent.coins, 'coins', Buzz.coins);

  void _buzz(Buzz buzz) {
    if (vibrationEnabled) unawaited(_haptics.play(buzz));
  }

  /// Lets the player hear a sound while choosing, even with sound turned off.
  /// A null [choice] is the event's standard sound.
  Future<void> preview(SoundEvent event, SoundChoice? choice) async {
    final standard = switch (event) {
      SoundEvent.tap => 'button_tap',
      SoundEvent.yourTurn => 'your_turn',
      SoundEvent.roll => 'dice_roll',
      SoundEvent.six => 'dice_six',
      SoundEvent.noMove => 'no_move',
      SoundEvent.move => 'hop_4',
      SoundEvent.pawnOut => 'pawn_out',
      SoundEvent.cut => 'token_cut',
      SoundEvent.home => 'token_home',
      SoundEvent.gateOpen => 'gate_open',
      SoundEvent.clock => 'clock_tick',
      SoundEvent.coins => 'coins',
      SoundEvent.win => 'game_win',
      SoundEvent.gameEnd => 'game_end',
    };
    await _start(event, standard, choice);
  }

  /// Without Premium, a player's own sounds rest and the standard ones play.
  Future<void> _play(SoundEvent event, String standard, Buzz? buzz) async {
    if (buzz != null) _buzz(buzz);
    if (!soundEnabled) return;
    final choice = choices[event];
    await _start(event, standard,
        choice is OwnSound && !premium.isActive() ? null : choice);
  }

  Future<void> _start(SoundEvent event, String standard, SoundChoice? choice) async {
    final sound = switch (choice) {
      NoSound() => null,
      BuiltInSound(:final file) => file,
      OwnSound(:final path) => path,
      null => standard,
    };
    if (sound == null) return;
    final own = choice is OwnSound;
    try {
      final player = await (_players[sound] ??= _load(sound, own: own));
      await player.stop();
      await player.resume();
      if (own) {
        _stops[sound]?.cancel();
        _stops[sound] = Timer(event.longest, player.stop);
      }
    } catch (_) {
      // A missing sound should never interrupt play; load it afresh next time
      _players.remove(sound);
      if (own) await _start(event, standard, null);
    }
  }

  /// Each sound keeps its own player, loaded the first time it is needed, so it
  /// starts at once and doesn't cut off another.
  Future<AudioPlayer> _load(String sound, {required bool own}) async {
    // Without this, every sound would stop the music the player is listening to
    await (_ready ??= AudioPlayer.global.setAudioContext(const AudioContext(
      android: AudioContextAndroid(
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.game,
        audioFocus: AndroidAudioFocus.none,
      ),
    )));
    final player = AudioPlayer();
    await player.setReleaseMode(ReleaseMode.stop); // keep it loaded
    // The quick mode only takes short clips
    await player.setPlayerMode(own ? PlayerMode.mediaPlayer : PlayerMode.lowLatency);
    await player.setSource(own ? DeviceFileSource(sound) : AssetSource('audio/$sound.wav'));
    return player;
  }

  void dispose() {
    for (final stop in _stops.values) {
      stop.cancel();
    }
    for (final player in _players.values) {
      player.then((p) => p.dispose()).ignore();
    }
    _players.clear();
  }
}
