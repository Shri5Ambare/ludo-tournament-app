// lib/models/game_options.dart
import '../core/constants/app_constants.dart';
import 'game_models.dart';

/// Everything about how a game is played, shared by single games and
/// tournaments. The player's choice is saved and used for every new game.
class GameOptions {
  final String mode;
  final int turnSeconds;
  final String difficulty;
  final CustomRules rules;
  const GameOptions({
    this.mode = GameMode.classic,
    this.turnSeconds = AppConstants.defaultTurnSeconds,
    this.difficulty = AIDifficulty.medium,
    this.rules = const CustomRules(),
  });

  GameOptions copyWith(
          {String? mode, int? turnSeconds, String? difficulty, CustomRules? rules}) =>
      GameOptions(
        mode: mode ?? this.mode,
        turnSeconds: turnSeconds ?? this.turnSeconds,
        difficulty: difficulty ?? this.difficulty,
        rules: rules ?? this.rules,
      );

  Map<String, dynamic> toJson() =>
      {'mode': mode, 'difficulty': difficulty, 'rules': rules.toJson()};

  factory GameOptions.fromJson(Map<String, dynamic> m, {required int turnSeconds}) =>
      GameOptions(
        mode: m['mode'] as String,
        turnSeconds: turnSeconds,
        difficulty: m['difficulty'] as String,
        rules: CustomRules.fromJson(Map<String, dynamic>.from(m['rules'] as Map)),
      );
}

/// How the person holding the phone rolls.
enum RollStyle {
  tap, // tap or shake, and the die tumbles in its place
  swipe, // the die flies across the board
  auto, // the game rolls for them
}
