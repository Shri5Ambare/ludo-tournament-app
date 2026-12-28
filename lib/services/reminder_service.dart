import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import '../core/l10n/words.dart';

final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService());

/// The optional daily reminder. The phone itself shows it; nothing is sent
/// anywhere. Android only.
class ReminderService {
  static const int _id = 1;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _started = false;

  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _start() async {
    if (_started) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification')),
    );
    _started = true;
  }

  /// Asks Android to allow notifications. True if they are allowed.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      await _start();
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    } catch (e) {
      debugPrint('Could not ask to show notifications: $e');
      return false;
    }
  }

  /// The next time the clock shows [minutes] after midnight.
  @visibleForTesting
  static DateTime nextAt(int minutes, DateTime now) {
    final today = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    return today.isAfter(now)
        ? today
        : DateTime(now.year, now.month, now.day + 1, minutes ~/ 60, minutes % 60);
  }

  /// Shows a reminder every day at [minutes] after midnight, or never again if
  /// null. Called at each start too, which also follows changes of time zone.
  Future<void> schedule(int? minutes) async {
    if (!isSupported) return;
    try {
      await _start();
      await _plugin.cancel(id: _id);
      if (minutes == null) return;
      await _plugin.zonedSchedule(
        id: _id,
        title: tr('Time for a game of Ludo?'),
        body: tr("See today's gift and your three missions."),
        scheduledDate: tz.TZDateTime.from(nextAt(minutes, DateTime.now()), tz.UTC),
        matchDateTimeComponents: DateTimeComponents.time,
        // Needs no exact-alarm permission; Android may show it a little late
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminder',
            tr('Daily reminder'),
            channelDescription: tr('One reminder a day, at the time you choose'),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Could not set the reminder: $e');
    }
  }
}
