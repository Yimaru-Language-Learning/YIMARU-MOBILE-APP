import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:yimaru_app/app/app.bottomsheets.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/models/active_ad.dart';
import 'package:yimaru_app/models/user.dart';
import 'package:yimaru_app/services/ads_service.dart';
import 'package:yimaru_app/services/status_checker_service.dart';
import 'package:yimaru_app/services/localization_service.dart';
import 'package:yimaru_app/services/url_launcher_service.dart';
import 'package:yimaru_app/ui/common/app_strings.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:yimaru_app/ui/common/enmus.dart';

import '../../../services/authentication_service.dart';
import '../../../services/developer_mode_service.dart';
import '../../../services/in_app_notification_service.dart';

class HomeViewModel extends ReactiveViewModel {
  // Dependency injection
  final _statusChecker = locator<StatusCheckerService>();

  final _bottomSheetService = locator<BottomSheetService>();

  final _developerModeService = locator<DeveloperModeService>();

  final _authenticationService = locator<AuthenticationService>();

  final _inAppNotificationService = locator<InAppNotificationService>();

  final _adsService = locator<AdsService>();

  final _localizationService = locator<LocalizationService>();

  final _urlLauncherService = locator<UrlLauncherService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [
        _authenticationService,
        _developerModeService,
        _inAppNotificationService
      ];

  // Current user
  User? get _user => _authenticationService.user;

  User? get user => _user;

  // Logout state
  StateObjects get _state => _authenticationService.state;

  StateObjects get state => _state;

  // Developer mode
  bool get isDeveloperModeEnabled => _developerModeService.developerModeEnabled;

  // Bottom navigation
  int _currentPage = 0;

  int get currentPage => _currentPage;

  // Bottom navigation
  void showBottomSheet() {
    _bottomSheetService.showCustomSheet(
      title: ksHomeBottomSheetTitle,
      variant: BottomSheetType.notice,
      description: ksHomeBottomSheetDescription,
    );
  }

  void setCurrentIndex(int index) {
    _currentPage = index;
    rebuildUi();
  }

  // Remote api calls

  // In-app update
  Future<void> initInAppNotification() async {
    if (await _statusChecker.checkConnection()) {
      await _inAppNotificationService.getUnreadNotifications();
    }
  }

  Future<ActiveAd?> getHomeAd() async {
    final userId = user?.userId;
    if (isDeveloperModeEnabled || userId == null) return null;

    final language =
        _localizationService.selectedLanguage['code'] as String? ?? 'en';
    try {
      return await _adsService.getActiveAd(
        userId: userId,
        language: language,
      );
    } on DioException catch (error) {
      debugPrint('Failed to fetch active ad: ${error.message}');
    } on FormatException catch (error) {
      debugPrint('Invalid active ad response: $error');
    } on PlatformException catch (error) {
      debugPrint('Failed to load local ad frequency data: $error');
    } on StateError catch (error) {
      debugPrint('Failed to load local ad frequency data: $error');
    }
    return null;
  }

  Future<void> recordAdEvent(
    ActiveAd ad,
    AdEventType eventType,
  ) async {
    final userId = user?.userId;
    if (userId == null) return;

    try {
      await _adsService.recordEvent(
        ad,
        eventType,
        userId: userId,
      );
    } on DioException catch (error) {
      debugPrint(
        'Failed to record ad ${eventType.name} event: ${error.message}',
      );
    } on PlatformException catch (error) {
      debugPrint('Failed to store ad frequency data: $error');
    } on StateError catch (error) {
      debugPrint('Failed to store ad frequency data: $error');
    }
  }

  Future<void> openAdTarget(ActiveAd ad) async {
    final uri = Uri.tryParse(ad.targetUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      debugPrint('Refusing to open invalid ad target URL');
      return;
    }

    await recordAdEvent(ad, AdEventType.click);
    try {
      await _urlLauncherService.launchUri(uri.toString());
    } on PlatformException catch (error) {
      debugPrint('Failed to open ad target URL: $error');
    }
  }
}
