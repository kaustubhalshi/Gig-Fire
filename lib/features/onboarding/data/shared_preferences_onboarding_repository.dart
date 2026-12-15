import 'package:shared_preferences/shared_preferences.dart';

import '../domain/onboarding_preferences.dart';

class SharedPreferencesOnboardingRepository implements OnboardingPreferences {
  const SharedPreferencesOnboardingRepository(this._preferences);

  static const _key = 'onboarding.completed';

  final SharedPreferencesAsync _preferences;

  @override
  Future<bool> isComplete() async {
    try {
      return await _preferences.getBool(_key) ?? false;
    } on Exception {
      return false;
    }
  }

  @override
  Future<void> markComplete() => _preferences.setBool(_key, true);
}
