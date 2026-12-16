import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/gigfire_app.dart';
import 'app/initialize_firebase.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/data/firestore_user_profile_repository.dart';
import 'features/collaboration/data/firestore_shared_list_repository.dart';
import 'features/notifications/data/android_notifications.dart';
import 'features/notifications/data/local_reminder_preferences.dart';
import 'features/notifications/presentation/notification_cubit.dart';
import 'features/onboarding/data/shared_preferences_onboarding_repository.dart';
import 'features/settings/data/shared_preferences_theme_repository.dart';
import 'features/tasks/data/firestore_task_repository.dart';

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
  const tasks = FirestoreTaskRepository();
  final notifications =
      !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          Firebase.apps.isNotEmpty
      ? NotificationCubit(
          AndroidNotifications(),
          LocalReminderPreferences(localPreferences),
          tasks,
        )
      : null;

  runApp(
    GigFireApp(
      themePreferences: themePreferences,
      initialPreference: initialPreference,
      onboardingPreferences: onboardingPreferences,
      onboardingComplete: onboardingComplete,
      authRepository: FirebaseAuthRepository(localPreferences),
      userProfiles: const FirestoreUserProfileRepository(),
      tasks: tasks,
      sharedLists: const FirestoreSharedListRepository(),
      notifications: notifications,
    ),
  );
}
