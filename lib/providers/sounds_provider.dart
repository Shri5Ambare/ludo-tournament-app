// lib/providers/sounds_provider.dart
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/sound_event.dart';
import '../services/sound_file_service.dart';

/// The sounds the player has changed. An event that isn't here plays its
/// standard sound.
final soundsProvider =
    StateNotifierProvider<SoundsNotifier, Map<SoundEvent, SoundChoice>>(
        (ref) => SoundsNotifier(ref));

class SoundsNotifier extends StateNotifier<Map<SoundEvent, SoundChoice>> {
  static const String _key = 'sounds';
  final Ref _ref;

  SoundsNotifier(this._ref) : super(const {}) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (!mounted || saved == null) return;
    try {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      state = {
        for (final event in SoundEvent.values)
          if (SoundChoice.fromJson(json[event.name]) case final choice?) event: choice
      };
    } catch (_) {
      // Unreadable: every event keeps its standard sound
    }
  }

  /// Null goes back to the standard sound.
  Future<void> set(SoundEvent event, SoundChoice? choice) async {
    final before = state[event];
    state = {
      for (final e in state.entries)
        if (e.key != event) e.key: e.value,
      if (choice != null) event: choice,
    };
    await _save();
    if (before is OwnSound && before != choice) {
      await _ref.read(soundFileServiceProvider).delete(before);
    }
  }

  Future<void> reset() async {
    final own = state.values.whereType<OwnSound>().toList();
    state = const {};
    await _save();
    for (final sound in own) {
      await _ref.read(soundFileServiceProvider).delete(sound);
    }
  }

  Future<void> _save() async {
    final json = jsonEncode(
        {for (final e in state.entries) e.key.name: e.value.toJson()});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, json);
  }
}
