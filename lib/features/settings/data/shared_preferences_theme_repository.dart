import 'package:shared_preferences/shared_preferences.dart';

import '../domain/theme_preferences.dart';

class SharedPreferencesThemeRepository implements ThemePreferences {
  const SharedPreferencesThemeRepository(this._preferences);

  static const _key = 'appearance.theme';

  final SharedPreferencesAsync _preferences;

  @override
  Future<ThemePreference> load() async {
    try {
      return switch (await _preferences.getString(_key)) {
        'light' => ThemePreference.light,
        'dark' => ThemePreference.dark,
        'system' => ThemePreference.system,
        _ => ThemePreference.light,
      };
    } on Exception {
      return ThemePreference.light;
    }
  }

  @override
  Future<void> save(ThemePreference preference) {
    return _preferences.setString(_key, preference.name);
  }
}
