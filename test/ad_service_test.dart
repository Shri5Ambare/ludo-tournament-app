import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo_tournament_app/core/ads/ad_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/google_mobile_ads');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late bool videoWaiting;

  setUp(() => messenger.setMockMethodCallHandler(
      channel,
      (call) async =>
          call.method == 'MobileAds#isPreloadedAdAvailable' ? videoWaiting : null));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a reward is offered only while a preloaded video is waiting', () async {
    final ads = AdService();
    videoWaiting = true;
    await ads.refresh();
    expect(ads.rewardedReady.value, isFalse, reason: 'ads have not started');

    ads.isReady.value = true;
    await ads.refresh();
    expect(ads.rewardedReady.value, isTrue);

    videoWaiting = false; // expired while offline
    await ads.refresh();
    expect(ads.rewardedReady.value, isFalse);
  });

  test('no coins when the video expired before the tap', () async {
    final ads = AdService()..isReady.value = true;
    videoWaiting = true;
    await ads.refresh();

    videoWaiting = false;
    expect(await ads.showRewarded(), isFalse);
    await pumpEventQueue();
    expect(ads.rewardedReady.value, isFalse);
  });
}
