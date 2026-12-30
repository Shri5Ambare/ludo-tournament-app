// lib/widgets/ui/tap.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/audio_service.dart';

/// The game's sounds and vibration, for widgets without a ref.
AudioService feelOf(BuildContext context) =>
    ProviderScope.containerOf(context, listen: false).read(audioServiceProvider);

/// [action] with the click every button in the app makes. Null stays null, so a
/// button that is switched off stays switched off.
VoidCallback? withTap(BuildContext context, VoidCallback? action) => action == null
    ? null
    : () {
        feelOf(context).playTap();
        action();
      };
