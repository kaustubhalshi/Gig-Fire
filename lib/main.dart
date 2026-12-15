import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/gigfire_app.dart';
import 'app/initialize_firebase.dart';
import 'features/onboarding/data/shared_preferences_onboarding_repository.dart';
import 'features/settings/data/shared_preferences_theme_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebase();

  final localPreferences = SharedPreferencesAsync();
  final themePreferences = SharedPreferencesThemeRepository(localPreferences);
  final onboardingPreferences = SharedPreferencesOnboardingRepository(
    localPreferences,
  );
  final initialPreference = await themePreferences.load();
  final onboardingComplete = await onboardingPreferences.isComplete();

  runApp(
    GigFireApp(
      themePreferences: themePreferences,
      initialPreference: initialPreference,
      onboardingPreferences: onboardingPreferences,
      onboardingComplete: onboardingComplete,
    ),
  );
}
