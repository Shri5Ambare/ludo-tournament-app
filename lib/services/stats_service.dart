import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ads/ad_config.dart';

final statsProvider = Provider<StatsService>((ref) => StatsService());

/// Anonymous play statistics through Firebase Analytics: how many people come
/// back, and which parts of the game they use.
///
/// Stays off without android/app/google-services.json, in test builds, where
/// the law asks for consent first, and for players who opt out in Settings.
class StatsService {
  /// Sends one event. Null while statistics are off.
  Future<void> Function(String name, Map<String, Object> details)? _send;
  Future<void> Function(bool on)? _switch;
  bool _starting = false;
  bool _consentFree = false;
  bool _wanted = false; // until the player's settings have loaded

  /// Whether this player can choose, so Settings knows to show the switch.
  final ValueNotifier<bool> available = ValueNotifier(false);

  bool get isOn => available.value && _wanted;

  /// [consentFree] is true where Google's consent check says none is needed.
  Future<void> start({required bool consentFree}) async {
    _consentFree = consentFree;
    if (_switch == null) {
      if (!consentFree || _starting) return;
      _starting = true;
      try {
        await connect();
      } catch (e) {
        debugPrint('Statistics are off: $e');
      }
      _starting = false;
      if (_switch == null) return;
    }
    await _apply();
  }

  @protected
  Future<void> connect() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || !AdConfig.useLiveAds) return;
    await Firebase.initializeApp();
    final analytics = FirebaseAnalytics.instance;
    use(
      send: (name, details) => analytics.logEvent(name: name, parameters: details),
      turnOn: analytics.setAnalyticsCollectionEnabled,
    );
  }

  @protected
  void use({
    required Future<void> Function(String, Map<String, Object>) send,
    required Future<void> Function(bool) turnOn,
  }) {
    _send = send;
    _switch = turnOn;
  }

  /// The player's own choice in Settings.
  Future<void> setWanted(bool wanted) async {
    _wanted = wanted;
    await _apply();
  }

  Future<void> _apply() async {
    available.value = _switch != null && _consentFree;
    try {
      await _switch?.call(isOn);
    } catch (e) {
      debugPrint('Could not switch statistics: $e');
    }
  }

  void log(String name, [Map<String, Object> details = const {}]) {
    if (!isOn) return;
    unawaited(_send!(name, details).catchError(
        (Object e) => debugPrint('Statistic not sent: $e')));
  }
}
