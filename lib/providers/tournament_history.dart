// lib/providers/tournament_history.dart
import 'package:hive/hive.dart';

class TournamentRecord {
  final String name;
  final String champion;
  final int playerCount;
  final DateTime finishedAt;
  const TournamentRecord(
      {required this.name, required this.champion, required this.playerCount, required this.finishedAt});

  Map<String, dynamic> toMap() => {
        'name': name,
        'champion': champion,
        'playerCount': playerCount,
        'finishedAt': finishedAt.toIso8601String(),
      };

  factory TournamentRecord.fromMap(Map map) => TournamentRecord(
        name: map['name'] as String,
        champion: map['champion'] as String,
        playerCount: map['playerCount'] as int,
        finishedAt: DateTime.parse(map['finishedAt'] as String),
      );
}

/// Finished tournaments, newest first, kept on this device.
class TournamentHistory {
  static const String _box = 'settings', _key = 'tournamentHistory';
  static const int _limit = 50;

  static List<TournamentRecord> load() => !Hive.isBoxOpen(_box)
      ? const []
      : [
          for (final m in Hive.box(_box).get(_key, defaultValue: const []) as List)
            TournamentRecord.fromMap(m as Map)
        ];

  static void add(TournamentRecord record) {
    if (!Hive.isBoxOpen(_box)) return;
    Hive.box(_box).put(_key,
        [record, ...load()].take(_limit).map((r) => r.toMap()).toList());
  }
}
