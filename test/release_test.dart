import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/constants/app_constants.dart';

void main() {
  test('the web privacy policy says the same as the one in the app', () {
    final page = File('docs/privacy-policy.html').readAsStringSync();
    for (final line in File('assets/legal/privacy_policy.txt').readAsLinesSync()) {
      final text = line.replaceFirst(RegExp(r'^[#-] '), '');
      if (text.isNotEmpty) expect(page, contains('>$text<'));
    }
  });

  test('the app asks for no more permissions than the policy describes', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final asked = RegExp(r'uses-permission android:name="android\.permission\.(\w+)"')
        .allMatches(manifest)
        .map((m) => m[1]);
    expect(asked, unorderedEquals([
      'INTERNET', 'ACCESS_NETWORK_STATE', 'VIBRATE', 'WAKE_LOCK',
      'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED',
    ]));
  });

  test('statistics are only connected once the policy mentions them', () {
    final policy = File('assets/legal/privacy_policy.txt').readAsStringSync();
    expect(policy.contains('Firebase Analytics'),
        File('android/app/google-services.json').existsSync());
  });

  for (final file in ['store/listing.md', 'store/listing-ne.md']) {
    test('$file fits the limits in the Play Console', () {
      final listing = File(file).readAsStringSync();
      String part(String title) =>
          listing.split('## $title\n')[1].split('\n## ').first.trim();
      expect(part('App name').length, lessThanOrEqualTo(30));
      expect(part('Short description').length, lessThanOrEqualTo(80));
      expect(part('Full description').length, lessThanOrEqualTo(4000));
    });
  }

  test('both listings have a full set of pictures', () {
    for (final folder in ['store/images', 'store/images/ne']) {
      final names = [for (final f in Directory(folder).listSync()) f.uri.pathSegments.last];
      expect(names.where((n) => n.startsWith('phone-')), hasLength(8)); // Google's limit
      expect(names, contains('feature-graphic.png'));
    }
  });

  test('screens that need the server stay hidden', () {
    expect(AppConstants.onlineEnabled, isFalse);
  });
}
