import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yimaru_app/models/active_ad.dart';
import 'package:yimaru_app/services/ads_service.dart';
import 'package:yimaru_app/services/api_service.dart';

class _FakeApiService extends Fake implements ApiService {
  final List<
      ({
        int adId,
        String eventType,
        String platform,
        String exposureId,
        String sessionId
      })> recordedEvents = [];

  @override
  Future<ActiveAd?> getActiveAd({
    required String language,
    required String sessionId,
  }) async =>
      _activeAd(sessionId);

  @override
  Future<void> recordAdEvent({
    required int adId,
    required String eventType,
    required String platform,
    required String exposureId,
    required String sessionId,
  }) async {
    recordedEvents.add((
      adId: adId,
      eventType: eventType,
      platform: platform,
      exposureId: exposureId,
      sessionId: sessionId,
    ));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeApiService apiService;
  late AdsService adsService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    apiService = _FakeApiService();
    adsService = AdsService(
      apiService: apiService,
      platformOverride: 'android',
    );
  });

  test('once-ever campaign is suppressed after its impression', () async {
    final firstAd = await adsService.getActiveAd(userId: 7, language: 'en');
    expect(firstAd, isNotNull);

    await adsService.recordEvent(
      firstAd!,
      AdEventType.impression,
      userId: 7,
    );

    final secondAd = await adsService.getActiveAd(userId: 7, language: 'en');
    expect(secondAd, isNull);
    expect(apiService.recordedEvents, [
      (
        adId: firstAd.id,
        eventType: 'IMPRESSION',
        platform: 'android',
        exposureId: firstAd.exposureId,
        sessionId: firstAd.sessionId,
      ),
    ]);

    final otherUserAd = await adsService.getActiveAd(userId: 8, language: 'en');
    expect(otherUserAd, isNotNull);
  });
}

ActiveAd _activeAd(String sessionId) => ActiveAd(
      id: 42,
      title: 'Study abroad support',
      body: 'Talk with an advisor.',
      imageUrl: 'https://example.com/ad.webp',
      ctaText: 'Book a consultation',
      targetUrl: 'https://example.com/consultation',
      frequency: 'once_ever',
      exposureId: 'exposure-id',
      sessionId: sessionId,
    );
