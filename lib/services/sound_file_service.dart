// lib/services/sound_file_service.dart
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/sound_event.dart';

final soundFileServiceProvider = Provider((ref) => SoundFileService());

/// Why a file couldn't be used.
enum SoundFileProblem { tooBig, notSound, unreadable }

/// Lets the player choose a sound on their phone. MainActivity.kt opens
/// Android's own file chooser, which needs no permission, and copies the one
/// file into the app's private storage. It is never sent anywhere.
class SoundFileService {
  static const channel = MethodChannel('ludo/sounds');
  static const int maxBytes = 10 * 1024 * 1024;

  /// Null if the player closed the chooser. Throws a [SoundFileProblem].
  Future<OwnSound?> choose(SoundEvent event) async {
    try {
      final picked = await channel.invokeMapMethod<String, String>(
          'choose', {'event': event.name, 'maxBytes': maxBytes});
      return picked == null ? null : OwnSound(picked['path']!, picked['name']!);
    } on PlatformException catch (e) {
      throw switch (e.code) {
        'too_big' => SoundFileProblem.tooBig,
        'not_sound' => SoundFileProblem.notSound,
        _ => SoundFileProblem.unreadable,
      };
    } on MissingPluginException {
      throw SoundFileProblem.unreadable; // not Android
    }
  }

  /// Removes the app's copy. The player's own file is never touched.
  Future<void> delete(OwnSound sound) async {
    try {
      await File(sound.path).delete();
    } on FileSystemException {
      // Already gone
    }
  }
}
