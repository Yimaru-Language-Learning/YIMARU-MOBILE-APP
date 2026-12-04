import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/models/active_ad.dart';
import 'package:yimaru_app/services/api_service.dart';

enum AdEventType {
  impression,
  click,
  dismiss,
}

class AdsService {
  AdsService({
    ApiService? apiService,
    Future<SharedPreferences> Function()? preferencesProvider,
    String? platformOverride,
  })  : _apiService = apiService ?? locator<ApiService>(),
        _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance,
        _platformOverride = platformOverride;

  final ApiService _apiService;
  final Future<SharedPreferences> Function() _preferencesProvider;
  final String? _platformOverride;
  final Uuid _uuid = const Uuid();

  late final String _sessionId = _uuid.v4();

  Future<ActiveAd?> getActiveAd({
    required int userId,
    required String language,
  }) async {
    final ad = await _apiService.getActiveAd(
      language: language,
      sessionId: _sessionId,
    );
    if (ad == null) return null;
    if (ad.sessionId != _sessionId) {
      throw const FormatException('Active ad session does not match request');
    }
    if (await _hasReachedFrequencyCap(userId, ad)) return null;
    return ad;
  }

  Future<void> recordEvent(
    ActiveAd ad,
    AdEventType eventType, {
    required int userId,
  }) async {
    if (eventType == AdEventType.impression) {
      await _markShown(userId, ad);
    }

    await _apiService.recordAdEvent(
      adId: ad.id,
      eventType: eventType.name.toUpperCase(),
      platform: _platform,
      exposureId: ad.exposureId,
      sessionId: ad.sessionId,
    );
  }

  String get _platform {
    if (_platformOverride != null) return _platformOverride!;
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    throw UnsupportedError('Ad events are supported only on Android and iOS');
  }

  Future<bool> _hasReachedFrequencyCap(int userId, ActiveAd ad) async {
    final preferences = await _preferencesProvider();
    switch (ad.frequency) {
      case 'once_per_day':
        return preferences.getString(_preferenceKey(userId, ad, 'day')) ==
            _eatDateString();
      case 'once_per_session':
        return preferences.getString(_preferenceKey(userId, ad, 'session')) ==
            ad.sessionId;
      case 'once_ever':
        return preferences.getBool(_preferenceKey(userId, ad, 'ever')) ?? false;
      default:
        throw FormatException('Unsupported ad frequency: ${ad.frequency}');
    }
  }

  Future<void> _markShown(int userId, ActiveAd ad) async {
    final preferences = await _preferencesProvider();
    final saved = switch (ad.frequency) {
      'once_per_day' => await preferences.setString(
          _preferenceKey(userId, ad, 'day'),
          _eatDateString(),
        ),
      'once_per_session' => await preferences.setString(
          _preferenceKey(userId, ad, 'session'),
          ad.sessionId,
        ),
      'once_ever' =>
        await preferences.setBool(_preferenceKey(userId, ad, 'ever'), true),
      _ => throw FormatException('Unsupported ad frequency: ${ad.frequency}'),
    };

    if (!saved) {
      throw StateError('Failed to store the ad frequency cap');
    }
  }

  String _preferenceKey(int userId, ActiveAd ad, String cap) =>
      'ads.$userId.${ad.id}.$cap';

  String _eatDateString() {
    final eat = DateTime.now().toUtc().add(const Duration(hours: 3));
    final month = eat.month.toString().padLeft(2, '0');
    final day = eat.day.toString().padLeft(2, '0');
    return '${eat.year}-$month-$day';
  }
}
