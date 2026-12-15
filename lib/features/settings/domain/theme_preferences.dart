enum ThemePreference { system, light, dark }

abstract interface class ThemePreferences {
  Future<ThemePreference> load();

  Future<void> save(ThemePreference preference);
}
