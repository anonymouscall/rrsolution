import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/utils/formatters.dart';
import '../models/app_settings.dart';
import '../services/cms_api_client.dart';
import '../services/image_compression_service.dart';
import '../services/local_storage_service.dart';
import '../services/push_notification_service.dart';

final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService();
});

final cmsApiClientProvider = Provider<CmsApiClient>((ref) {
  final storage = ref.watch(localStorageServiceProvider);
  return CmsApiClient(localStorage: storage);
});

final imageCompressionServiceProvider = Provider<ImageCompressionService>((ref) {
  return ImageCompressionService();
});

final pushNotificationServiceProvider = Provider<PushNotificationService>((ref) {
  final apiClient = ref.watch(cmsApiClientProvider);
  return PushNotificationService(apiClient: apiClient);
});

class AppSettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final apiClient = ref.watch(cmsApiClientProvider);
    return apiClient.fetchAppSettings();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final apiClient = ref.read(cmsApiClientProvider);
      return apiClient.fetchAppSettings();
    });
  }
}

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

final appPackageVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  } catch (_) {
    return '1.0.0';
  }
});

final forceUpdateRequiredProvider = FutureProvider<bool>((ref) async {
  final settings = await ref.watch(appSettingsProvider.future);
  final currentVersion = await ref.watch(appPackageVersionProvider.future);
  return Formatters.isVersionLower(
    currentVersion,
    settings.minSupportedVersion,
  );
});
