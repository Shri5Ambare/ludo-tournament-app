import 'package:flutter/widgets.dart';
import 'nepali.dart';

/// The languages of the game. English text is written in the code itself;
/// [nepali] holds its translation.
class Words {
  static const String english = 'en';
  static const String nepali = 'ne';

  static String _language = english;
  static String get language => _language;
  static bool get isNepali => _language == nepali;

  /// Switches language and redraws everything on screen, constant widgets too.
  static void use(String language) {
    if (language == _language) return;
    _language = language;
    void redraw(Element e) {
      e.markNeedsBuild();
      e.visitChildren(redraw);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(redraw);
  }
}

/// [text] in the player's language. `{name}` parts are filled from [values].
/// Text without a translation, such as a player's name, is returned as it is.
String tr(String text, [Map<String, Object> values = const {}]) {
  var s = Words.isNepali ? nepaliWords[text] ?? text : text;
  values.forEach((key, value) =>
      s = s.replaceAll('{$key}', value is num ? digits(value) : '$value'));
  return s;
}

/// A, B, C... or क, ख, ग...
String groupLetter(int i) =>
    Words.isNepali ? 'कखगघ'[i % 4] : String.fromCharCode(65 + i);

/// A number in the player's own digits.
String digits(num n) => Words.isNepali
    ? '$n'.replaceAllMapped(
        RegExp('[0-9]'), (m) => String.fromCharCode(0x0966 + int.parse(m[0]!)))
    : '$n';
