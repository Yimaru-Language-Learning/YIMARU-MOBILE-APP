import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:yimaru_app/ui/common/translations/locale_keys.g.dart';
import 'package:yimaru_app/services/authentication_service.dart';
import 'package:yimaru_app/services/onboarding_service.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/user.dart';
import '../../../services/api_service.dart';
import '../../../services/image_downloader_service.dart';
import '../../../services/in_app_update_service.dart';
import '../../../services/localization_service.dart';
import '../../../services/status_checker_service.dart';
import '../../../services/referral_service.dart';
import '../../../services/push_notification_service.dart';
import '../../common/enmus.dart';

class StartupViewModel extends ReactiveViewModel {
  // Dependency injection
  final _apiService = locator<ApiService>();

  final _statusChecker = locator<StatusCheckerService>();

  final _navigationService = locator<NavigationService>();

  final _onboardingService = locator<OnboardingService>();

  final _inAppUpdateService = locator<InAppUpdateService>();

  final _localizationService = locator<LocalizationService>();

  final _authenticationService = locator<AuthenticationService>();

  final _imageDownloaderService = locator<ImageDownloaderService>();

  final _referralService = locator<ReferralService>();

  final _pushNotificationService = locator<PushNotificationService>();

  @override
  List<ListenableServiceMixin> get listenableServices =>
      [_onboardingService, _authenticationService];

  // Current user
  User? get _user => _authenticationService.user;

  User? get user => _user;

  // Main startup and navigation logic
  Future runStartupLogic() async {
    await _localizationService.loadSelectedLanguage();

    final loggedIn = await _authenticationService.userLoggedIn();

    final firstTimeInstall = await _authenticationService.isFirstTimeInstall();

    await initialization();

    if (firstTimeInstall) {
      await _navigationService.replaceWithLandingView();
    } else {
      if (loggedIn) {
        await _authenticationService.getUser();
        await _syncDeviceToken();
        _pushNotificationService.listenForTokenRefresh(_registerToken);
        await _getProfileStatus();
        await _referralService.attributePendingIfAny();
      } else {
        // Removable
        await _navigationService.replaceWithLoginView();
      }
    }
  }

  Future<void> _syncDeviceToken() async {
    try {
      final token = await _pushNotificationService.getDeviceToken();
      if (token != null && token.isNotEmpty) {
        await _registerToken(token);
      }
    } catch (_) {}
  }

  Future<void> _registerToken(String token) async {
    try {
      await _apiService.registerDevice({
        'device_token': token,
        'platform': Platform.isAndroid ? 'android' : 'ios',
      });
    } catch (_) {}
  }

  // Navigation

  Future<void> replaceWithHome() async =>
      await _navigationService.replaceWithHomeView();

  Future<void> replaceWithFailure() async =>
      await _navigationService.replaceWithFailureView(
          label: LocaleKeys.check_internet.tr(),
          onTap: () async => await _getProfileStatus());

  Future<void> replaceWithOnboarding() async =>
      await _navigationService.replaceWithOnboardingView();

  // Remote api calls

  // Get profile status
  Future<void> _getProfileStatus() async {
    final bool? profileCompleted = _user?.profileCompleted;
    Map<String, dynamic> response = {};
    if (profileCompleted == null) {
      if (await _statusChecker.checkConnection()) {
        response = await _apiService.getProfileStatus(_user);
      } else {
        await replaceWithFailure();
      }
    } else if (!profileCompleted) {
      response = {'data': false, 'status': ResponseStatus.success};
    } else {
      response = {'data': true, 'status': ResponseStatus.success};
    }
    if (response['status'] == ResponseStatus.success && !response['data']) {
      await getOnboardingFields();
    } else if (response['status'] == ResponseStatus.success &&
        response['data']) {
      await saveProfileStatus(response['data']);

      await _getProfileData();

      await replaceWithHome();
    } else {
      await replaceWithFailure();
    }
  }

  // Save profile status
  Future<void> saveProfileStatus(bool value) async =>
      await _authenticationService.saveProfileStatus(value);

  // Get profile data
  Future<void> _getProfileData() async {
    bool? infoLoaded = _user?.userInfoLoaded ?? false;
    bool? profileCompleted = _user?.profileCompleted ?? false;

    if (!infoLoaded) {
      Map<String, dynamic> response = {};

      if (profileCompleted) {
        response = await _apiService.getProfileData(_user?.userId);

        if (response['status'] == ResponseStatus.success) {
          User user = response['data'] as User;

          await _authenticationService.saveUserData(user);

          String? image =
              await _imageDownloaderService.downloader(user.profilePicture);

          if (image != null) {
            await _authenticationService.saveProfilePicture(image);
          }
        }
      }
    }
  }

  // Onboarding fields
  Future<void> getOnboardingFields() async {
    bool response = await _onboardingService.getOnboardingFields();
    if (response) {
      await replaceWithOnboarding();
    } else {
      await replaceWithFailure();
    }
  }

  // In-app update
  Future<void> initialization() async {
    if (await _statusChecker.checkConnection()) {
      await _inAppUpdateService.checkForUpdate();
    }
  }
}
