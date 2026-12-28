import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_config.dart';
import 'package:ludo_tournament_app/core/ads/interstitial_policy.dart';

void main() {
  test('first game is ad free, then ads are spaced out', () {
    var now = DateTime(2026);
    final policy = InterstitialPolicy(now: () => now);
    expect(policy.canShow, isFalse);
    policy.onGameFinished();
    expect(policy.canShow, isFalse);
    policy.onGameFinished();
    expect(policy.canShow, isTrue);

    policy.onAdShown();
    now = now.add(AdConfig.minInterstitialGap - const Duration(seconds: 1));
    expect(policy.canShow, isFalse);
    now = now.add(const Duration(seconds: 1));
    expect(policy.canShow, isTrue);
  });

  test('live IDs are complete and belong to the same account as the app ID', () {
    final appId = File('android/gradle.properties')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('admobAppId='))
        .split('=')[1];
    final account = appId.split('~').first;
    expect(account, isNot('ca-app-pub-3940256099942544'), reason: "Google's test account");
    expect(AdConfig.liveIds.toSet(), hasLength(3));
    for (final id in AdConfig.liveIds) {
      expect(id, matches(RegExp('^$account/' r'\d{10}$')));
    }
  });

  test('debug and test builds only ever use Google test ads', () {
    expect(AdConfig.useLiveAds, isFalse);
    expect(AdConfig.bannerId, startsWith('ca-app-pub-3940256099942544/'));
    expect(AdConfig.interstitialId, startsWith('ca-app-pub-3940256099942544/'));
  });
}
