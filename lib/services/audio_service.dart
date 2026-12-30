// lib/services/audio_service.dart
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_provider.dart';
import 'haptics.dart';

final audioServiceProvider = Provider<AudioService>((ref) {
  final audio = AudioService();
  ref.listen(settingsProvider, (_, s) {
    audio.soundEnabled = s.soundEnabled;
    audio.vibrationEnabled = s.vibrationEnabled;
  }, fireImmediately: true);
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
  Future<void>? _ready;

  bool soundEnabled = true;
  bool vibrationEnabled = true;

  AudioService({Haptics? haptics}) : _haptics = haptics ?? Haptics();

  // ── Buttons ───────────────────────────────────────────────────────────────

  Future<void> playTap() => _play('button_tap', Buzz.tap);

  // ── The game ──────────────────────────────────────────────────────────────

  Future<void> playYourTurn() => _play('your_turn', Buzz.yourTurn);

  Future<void> playDiceRoll({bool fast = false, bool felt = true}) =>
      _play(fast ? 'dice_roll_fast' : 'dice_roll', felt ? Buzz.roll : null);

  /// The die has stopped on something other than a six. Felt, not heard.
  void playDieLanded() => _buzz(Buzz.land);
  Future<void> playSix() => _play('dice_six', Buzz.six);
  Future<void> playNoMove() => _play('no_move', Buzz.noMove);

  /// One wooden tap per square, timed to match Motion.hop.
  Future<void> playHops(int count, {bool fast = false, bool felt = true}) => _play(
      '${fast ? 'hop_fast' : 'hop'}_${count.clamp(1, 6)}',
      felt ? Buzz.hops(count) : null);

  Future<void> playPawnOut({bool felt = true}) =>
      _play('pawn_out', felt ? Buzz.pawnOut : null);
  Future<void> playTokenCut({bool felt = true}) =>
      _play('token_cut', felt ? Buzz.cut : null);
  Future<void> playTokenHome({bool felt = true}) =>
      _play('token_home', felt ? Buzz.home : null);

  /// Each of the last seconds of a turn.
  Future<void> playClock() => _play('clock_tick', Buzz.clock);

  Future<void> playWin() => _play('game_win', Buzz.win);

  /// The game is over and somebody else won it.
  Future<void> playGameEnd() => _play('game_end', Buzz.gameEnd);

  // ── Rewards ───────────────────────────────────────────────────────────────

  Future<void> playCoins() => _play('coins', Buzz.coins);

  void _buzz(Buzz buzz) {
    if (vibrationEnabled) unawaited(_haptics.play(buzz));
  }

  Future<void> _play(String name, Buzz? buzz) async {
    if (buzz != null) _buzz(buzz);
    if (!soundEnabled) return;
    try {
      final player = await (_players[name] ??= _load(name));
      await player.stop();
      await player.resume();
    } catch (_) {
      // A missing sound should never interrupt play; load it afresh next time
      _players.remove(name);
    }
  }

  /// Each sound keeps its own player, loaded the first time it is needed, so it
  /// starts at once and doesn't cut off another.
  Future<AudioPlayer> _load(String name) async {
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
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setSource(AssetSource('audio/$name.wav'));
    return player;
  }

  void dispose() {
    for (final player in _players.values) {
      player.then((p) => p.dispose()).ignore();
    }
    _players.clear();
  }
}
