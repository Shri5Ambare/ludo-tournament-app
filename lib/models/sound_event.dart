// lib/models/sound_event.dart
import 'package:equatable/equatable.dart';

/// Everything in the game that makes a sound the player can change.
enum SoundEvent {
  tap('Buttons'),
  yourTurn('Your turn'),
  roll('Dice roll'),
  six('Rolling a six'),
  noMove('No move possible'),
  move('Moving a pawn'),
  pawnOut('Bringing a pawn out'),
  cut('Cutting a pawn'),
  home('A pawn gets home'),
  gateOpen('The way home opens'),
  clock('Last 5 seconds of a turn'),
  coins('Getting coins'),
  win('Winning', longest: Duration(seconds: 15)),
  gameEnd('Losing to bots', longest: Duration(seconds: 15));

  final String label;

  /// A player's own file is stopped after this, so it can't run on for minutes.
  final Duration longest;
  const SoundEvent(this.label, {this.longest = const Duration(seconds: 5)});
}

/// What plays at one event.
sealed class SoundChoice extends Equatable {
  const SoundChoice();

  /// Built-in sounds that can be used at any event: file name and label.
  static const Map<String, String> library = {
    'pick_knock': 'Wooden knock',
    'pick_steel_drum': 'Steel drum',
    'pick_strings': 'Plucked strings',
    'pick_saxophone': 'Saxophone',
    'pick_glass': 'Glass',
    'pick_metal_pot': 'Metal pot',
    'pick_retro': 'Old video game',
    'game_win': 'Winning tune',
  };

  Object toJson();

  static SoundChoice? fromJson(Object? json) => switch (json) {
        'off' => const NoSound(),
        final String name when library.containsKey(name) => BuiltInSound(name),
        {'file': final String path, 'name': final String name} => OwnSound(path, name),
        _ => null,
      };
}

class NoSound extends SoundChoice {
  const NoSound();
  @override
  Object toJson() => 'off';
  @override
  List<Object?> get props => const [];
}

class BuiltInSound extends SoundChoice {
  final String file;
  const BuiltInSound(this.file);
  @override
  Object toJson() => file;
  @override
  List<Object?> get props => [file];
}

/// A file from the player's phone. The app keeps its own copy at [path].
class OwnSound extends SoundChoice {
  final String path;
  final String name;
  const OwnSound(this.path, this.name);
  @override
  Object toJson() => {'file': path, 'name': name};
  @override
  List<Object?> get props => [path, name];
}
