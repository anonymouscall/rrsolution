import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import 'app_providers.dart';

class AuthNotifier extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    final storage = ref.watch(localStorageServiceProvider);
    return storage.loadUser();
  }

  Future<void> sendOtp(String phone) async {
    final apiClient = ref.read(cmsApiClientProvider);
    await apiClient.sendOtp(phone);
  }

  Future<AppUser> verifyOtp(String phone, String otp) async {
    final apiClient = ref.read(cmsApiClientProvider);
    final user = await apiClient.verifyOtp(phone, otp);
    state = AsyncData(user);
    return user;
  }

  Future<AppUser?> updateSavedAddress(
    SavedAddress address, {
    String? name,
  }) async {
    final current = state.valueOrNull;
    if (current == null) {
      return null;
    }

    final existingList = current.savedAddresses;
    final updatedList = <SavedAddress>[];
    var replaced = false;

    for (final item in existingList) {
      if (item.id == address.id) {
        updatedList.add(address);
        replaced = true;
      } else {
        updatedList.add(
          address.isDefault ? item.copyWith(isDefault: false) : item,
        );
      }
    }
    if (!replaced) {
      updatedList.insert(0, address);
    }

    final apiClient = ref.read(cmsApiClientProvider);
    final updatedUser = await apiClient.updateUserAddresses(
      current.id,
      updatedList,
      name: name,
      authToken: current.authToken,
    );
    state = AsyncData(updatedUser);
    return updatedUser;
  }

  Future<void> logout() async {
    final storage = ref.read(localStorageServiceProvider);
    await storage.clearUser();
    state = const AsyncData(null);
  }

  Future<void> deleteAccount() async {
    final current = state.valueOrNull;
    final apiClient = ref.read(cmsApiClientProvider);
    final storage = ref.read(localStorageServiceProvider);

    if (current != null) {
      await apiClient.deleteAccount(
        current.id,
        authToken: current.authToken,
      );
    } else {
      await storage.clearSessionOnAccountDelete();
    }

    state = const AsyncData(null);
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AppUser?>(
  AuthNotifier.new,
);
