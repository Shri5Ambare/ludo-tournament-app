/// Days and weeks as the player's phone sees them. Weeks start on Monday.
class GameCalendar {
  static String day(DateTime t) => _key(DateTime.utc(t.year, t.month, t.day));

  /// The date of this week's Monday.
  static String week(DateTime t) => _key(_monday(t));

  /// Counts up by one each week.
  static int weekNumber(DateTime t) =>
      _monday(t).difference(DateTime.utc(2024, 1, 1)).inDays ~/ 7;

  /// Days left in the week, today included.
  static int daysLeft(DateTime t) => 8 - t.weekday;

  // UTC, so a clock change can't make a day 23 hours long
  static DateTime _monday(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day - (t.weekday - 1));
  static String _key(DateTime t) => t.toIso8601String().substring(0, 10);
}
