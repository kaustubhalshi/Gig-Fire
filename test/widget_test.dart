import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigfire/app/gigfire_app.dart';
import 'package:gigfire/features/auth/domain/auth_repository.dart';
import 'package:gigfire/features/auth/domain/user_profile_repository.dart';
import 'package:gigfire/features/auth/presentation/auth_video_shell.dart';
import 'package:gigfire/features/collaboration/domain/shared_list_repository.dart';
import 'package:gigfire/features/notifications/domain/due_reminder.dart';
import 'package:gigfire/features/notifications/presentation/notification_cubit.dart';
import 'package:gigfire/features/onboarding/domain/onboarding_preferences.dart';
import 'package:gigfire/features/settings/data/shared_preferences_theme_repository.dart';
import 'package:gigfire/features/settings/domain/theme_preferences.dart';
import 'package:gigfire/features/tasks/domain/task.dart';
import 'package:gigfire/features/tasks/domain/task_repository.dart';
import 'package:gigfire/features/tasks/presentation/bloc/task_list_cubit.dart';
import 'package:gigfire/features/tasks/presentation/task_due_period.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Each authentication screen uses its own video and reduced-motion poster',
    (tester) async {
      await _openLogin(tester);

      void expectScene(AuthVideoScene scene) {
        final shell = tester.widget<AuthVideoShell>(
          find.byType(AuthVideoShell),
        );
        expect(shell.scene, scene);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Image && widget.image == AssetImage(scene.poster),
          ),
          findsOneWidget,
        );
      }

      expectScene(AuthVideoScene.login);
      await tester.ensureVisible(find.text('Create an account'));
      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();
      expectScene(AuthVideoScene.registration);

      await tester.ensureVisible(find.text('Log in'));
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Forgot password?'));
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expectScene(AuthVideoScene.passwordReset);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectScene(AuthVideoScene.login);
      expect(
        AuthVideoScene.values.map((scene) => scene.clip).toSet(),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'Sign-in sends the welcome after checking notification permission',
    (tester) async {
      _disableTestAnimations(tester);
      final auth = _TestAuthRepository(signedIn: false);
      final tasks = _TestTaskRepository();
      final gateway = _TestNotificationGateway();
      final notifications = NotificationCubit(
        gateway,
        _TestReminderPreferences(),
        tasks,
      );
      addTearDown(auth.close);
      addTearDown(tasks.close);
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        auth: auth,
        tasks: tasks,
        notifications: notifications,
      );
      expect(gateway.permissionRequests, 0);
      expect(gateway.welcomes, isEmpty);

      final google = find.text('Continue with Google');
      await tester.ensureVisible(google);
      await tester.tap(google);
      await tester.pumpAndSettle();

      expect(find.text('My tasks'), findsOneWidget);
      expect(gateway.permissionRequests, 1);
      expect(notifications.state.allowed, isTrue);
      expect(gateway.welcomes, ['test-user']);

      await auth.signOut();
      await tester.pumpAndSettle();
      await tester.ensureVisible(google);
      await tester.tap(google);
      await tester.pumpAndSettle();
      expect(gateway.permissionRequests, 1);
      expect(gateway.welcomes, ['test-user', 'test-user']);
    },
  );

  testWidgets('Declining notification permission skips the sign-in welcome', (
    tester,
  ) async {
    _disableTestAnimations(tester);
    final auth = _TestAuthRepository(signedIn: false);
    final tasks = _TestTaskRepository();
    final gateway = _TestNotificationGateway()..grantWhenAsked = false;
    final notifications = NotificationCubit(
      gateway,
      _TestReminderPreferences(),
      tasks,
    );
    addTearDown(auth.close);
    addTearDown(tasks.close);
    await _launchApp(
      tester,
      _TestThemePreferences(ThemePreference.light),
      auth: auth,
      tasks: tasks,
      notifications: notifications,
    );

    await auth.signIn(email: 'gigfire@example.test', password: 'test-password');
    await tester.pumpAndSettle();

    expect(find.text('My tasks'), findsOneWidget);
    expect(gateway.permissionRequests, 1);
    expect(gateway.welcomes, isEmpty);
  });

  testWidgets(
    'Shared lists support creation, invites, and tasks isolated from the personal list',
    (tester) async {
      final now = DateTime.now();
      final personal = _TestTaskRepository([
        _testTask(
          'Personal invoice',
          dueDate: now,
          priority: TaskPriority.medium,
        ),
      ]);
      final shared = _TestSharedListRepository();
      addTearDown(personal.close);
      addTearDown(shared.close);
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        tasks: personal,
        sharedLists: shared,
      );

      await tester.tap(find.byTooltip('Shared lists'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New shared list'));
      await tester.pumpAndSettle();
      await _enterField(tester, 'List name', 'Weekend crew');
      await tester.tap(find.text('Create list'));
      await tester.pumpAndSettle();
      expect(find.text('Weekend crew'), findsOneWidget);
      expect(find.text('Personal invoice'), findsNothing);

      await tester.tap(find.text('New task'));
      await tester.pumpAndSettle();
      await _enterField(tester, 'Task title', 'Pack shared equipment');
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();
      expect(find.text('Pack shared equipment'), findsOneWidget);

      await tester.tap(find.byTooltip('List members'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create invite code'));
      await tester.pumpAndSettle();
      expect(find.text(_TestSharedListRepository.code), findsOneWidget);
      await tester.tap(find.text('Revoke code'));
      await tester.pumpAndSettle();
      expect(shared.revoked, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Weekend crew'), findsOneWidget);
      await tester.tap(find.text('Join with code'));
      await tester.pumpAndSettle();
      await _enterField(tester, 'Invite code', _TestSharedListRepository.code);
      await tester.tap(find.text('Join list'));
      await tester.pumpAndSettle();
      expect(find.text('Dispatch'), findsOneWidget);
      expect(find.text('Pack shared equipment'), findsNothing);

      await tester.tap(find.byTooltip('List members'));
      await tester.pumpAndSettle();
      expect(find.text('Create invite code'), findsNothing);
      await tester.tap(find.text('Leave list'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave list'));
      await tester.pumpAndSettle();
      expect(find.text('Shared lists'), findsOneWidget);
      expect(find.text('Dispatch'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Personal invoice'), findsOneWidget);
      expect(find.text('Pack shared equipment'), findsNothing);
    },
  );

  test('Due reminders group unfinished tasks by local calendar date', () {
    final today = DateTime(2026, 12, 16);
    final reminders = planDueReminders(
      [
        _testTask(
          'Overdue',
          dueDate: DateTime(2026, 12, 15),
          priority: TaskPriority.low,
        ),
        _testTask(
          'Completed',
          dueDate: today,
          priority: TaskPriority.high,
          completed: true,
        ),
        _testTask(
          'Pick up supplies',
          dueDate: today,
          priority: TaskPriority.medium,
        ),
        _testTask(
          'Send invoice',
          dueDate: DateTime(2026, 12, 16, 17),
          priority: TaskPriority.high,
        ),
        _testTask(
          'Year-end delivery',
          dueDate: DateTime(2027, 1, 1),
          priority: TaskPriority.low,
        ),
      ],
      today: today,
      minuteOfDay: 8 * 60 + 25,
    );

    expect(reminders, {
      20261216: (at: DateTime(2026, 12, 16, 8, 25), taskCount: 2),
      20270101: (at: DateTime(2027, 1, 1, 8, 25), taskCount: 1),
    });
  });

  testWidgets(
    'Android reminder settings request permission and keep the due digest in sync',
    (tester) async {
      _disableTestAnimations(tester);
      final now = DateTime.now();
      final due = DateTime(now.year, now.month, now.day + 1);
      final tasks = _TestTaskRepository([
        _testTask('Delivery', dueDate: due, priority: TaskPriority.high),
        _testTask('Invoice', dueDate: due, priority: TaskPriority.low),
      ]);
      final gateway = _TestNotificationGateway();
      final preferences = _TestReminderPreferences();
      final notifications = NotificationCubit(gateway, preferences, tasks);
      addTearDown(tasks.close);
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        tasks: tasks,
        notifications: notifications,
      );

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      final setting = find.text('Due-date reminders');
      await tester.ensureVisible(setting);
      expect(find.text('Copy FCM test token'), findsNothing);
      await tester.tap(setting);
      await tester.pumpAndSettle();

      final day = reminderDayId(due);
      expect(gateway.permissionRequests, 1);
      expect(gateway.welcomes, isEmpty);
      expect(gateway.uid, 'test-user');
      expect(gateway.reminders[day]?.taskCount, 2);
      expect(gateway.reminders[day]?.at.hour, 9);
      expect(preferences.minutes['test-user'], defaultReminderMinute);

      await tasks.setCompleted('test-user', 'Delivery', true);
      await tester.pumpAndSettle();
      expect(gateway.reminders[day]?.taskCount, 1);
      await tasks.deleteTask('test-user', 'Invoice');
      await tester.pumpAndSettle();
      expect(gateway.reminders, isEmpty);

      gateway.taps.add(null);
      await tester.pumpAndSettle();
      expect(find.text('My tasks'), findsOneWidget);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(gateway.uid, isNull);
      expect(preferences.minutes['test-user'], defaultReminderMinute);
    },
  );

  testWidgets('GigFire defaults to light even when the device uses dark mode', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final preferences = SharedPreferencesThemeRepository(
      _TestAsyncPreferences(),
    );
    await _launchApp(tester, preferences);

    expect(find.text('GigFire'), findsOneWidget);
    expect(find.text('My tasks'), findsOneWidget);
    final emptyPrompt = find.text('Big gigs start here.');
    expect(emptyPrompt, findsOneWidget);
    expect(tester.widget<Text>(emptyPrompt).style?.fontFamily, 'Caveat');

    final theme = Theme.of(tester.element(find.text('My tasks')));
    expect(theme.brightness, Brightness.light);
    expect(theme.useMaterial3, isTrue);
    expect(theme.textTheme.bodyMedium?.fontFamily, 'DM Sans');
    expect(theme.colorScheme.primary, const Color(0xFFFF7F5C));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF3FAF7));
  });

  testWidgets('Settings changes the theme and saves it across launches', (
    tester,
  ) async {
    final preferences = SharedPreferencesThemeRepository(
      _TestAsyncPreferences(),
    );
    await _launchApp(tester, preferences);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dark'));
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(await preferences.load(), ThemePreference.dark);
    final theme = Theme.of(tester.element(find.text('Appearance')));
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, const Color(0xFFFFA48C));
    expect(theme.scaffoldBackgroundColor, const Color(0xFF111C18));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('My tasks'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _launchApp(tester, preferences);
    expect(
      Theme.of(tester.element(find.text('My tasks'))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('A saved system preference follows platform brightness', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);

    final preferences = SharedPreferencesThemeRepository(
      _TestAsyncPreferences(),
    );
    await preferences.save(ThemePreference.system);
    await _launchApp(tester, preferences);
    expect(
      Theme.of(tester.element(find.text('My tasks'))).brightness,
      Brightness.dark,
    );

    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('My tasks'))).brightness,
      Brightness.light,
    );
  });

  testWidgets('Swiping and Next reveal all three onboarding pages', (
    tester,
  ) async {
    final theme = _TestThemePreferences(ThemePreference.light);
    final onboarding = _TestOnboardingPreferences(complete: false);
    await _launchApp(tester, theme, onboarding: onboarding);

    expect(find.text('Capture your gig work').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    expect(find.text('Get Started'), findsNothing);

    await tester.drag(find.byType(PageView), const Offset(-360, 0));
    await tester.pumpAndSettle();
    expect(find.text('See what’s due next').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(360, 0));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Keep your crew in sync').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Page 3 of 3'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(onboarding.complete, isTrue);
    expect(find.text('My tasks'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _launchApp(tester, theme, onboarding: onboarding);
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('Skip retries after a failed save and completes onboarding', (
    tester,
  ) async {
    final theme = _TestThemePreferences(ThemePreference.dark);
    final onboarding = _TestOnboardingPreferences(complete: false)
      ..failNextSave = true;
    await _launchApp(tester, theme, onboarding: onboarding);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(onboarding.complete, isFalse);
    expect(
      find.text('Couldn’t save your progress. Try again.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(onboarding.complete, isTrue);
    expect(find.text('My tasks'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await _launchApp(tester, theme, onboarding: onboarding);
    expect(find.text('My tasks'), findsOneWidget);
  });

  testWidgets(
    'A compact layout with large text keeps onboarding actions visible',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.textScaleFactorTestValue = 2;
      addTearDown(dispatcher.clearTextScaleFactorTestValue);

      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.dark),
        onboarding: _TestOnboardingPreferences(complete: false),
      );

      expect(find.text('Skip').hitTestable(), findsOneWidget);
      expect(find.text('Next').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Invalid login can be retried and sign-out returns to login', (
    tester,
  ) async {
    final profiles = _TestUserProfileRepository();
    final auth = await _openLogin(tester, userProfiles: profiles);
    auth.nextFailure = AuthFailure.invalidCredentials;
    expect(profiles.requestedIds, isEmpty);

    await _enterField(tester, 'Email address', ' worker@example.test ');
    await _enterField(tester, 'Password', 'test-password');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('email and password don’t match'),
      findsOneWidget,
    );
    expect(find.text('My tasks'), findsNothing);

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(auth.loginEmail, 'worker@example.test');
    expect(find.text('My tasks'), findsOneWidget);
    expect(profiles.requestedIds, ['test-user']);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Settings shows the account email and links Google in place', (
    tester,
  ) async {
    final auth = _TestAuthRepository();
    addTearDown(auth.close);
    final profiles = _TestUserProfileRepository();
    await _launchApp(
      tester,
      _TestThemePreferences(ThemePreference.light),
      auth: auth,
      userProfiles: profiles,
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('worker@example.test'), findsOneWidget);
    expect(find.text('Change photo'), findsOneWidget);
    await tester.tap(find.text('Link Google'));
    await tester.pumpAndSettle();

    expect(find.text('Google linked'), findsOneWidget);
    expect(find.text('Change email password'), findsOneWidget);
    expect(profiles.requestedIds, ['test-user']);
  });

  testWidgets('Settings adds a confirmed password to a Google account', (
    tester,
  ) async {
    final auth = _TestAuthRepository()
      ..googleLinked = true
      ..passwordLinked = false;
    addTearDown(auth.close);
    await _launchApp(
      tester,
      _TestThemePreferences(ThemePreference.light),
      auth: auth,
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set email password'));
    await tester.pumpAndSettle();
    await _enterField(tester, 'New password', 'replacement-password');
    await _enterField(tester, 'Confirm new password', 'different-password');
    await tester.tap(find.text('Save password'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords must match.'), findsOneWidget);
    expect(auth.newPassword, isNull);

    await _enterField(tester, 'Confirm new password', 'replacement-password');
    await tester.tap(find.text('Save password'));
    await tester.pumpAndSettle();
    expect(auth.newPassword, 'replacement-password');
    expect(find.text('Change email password'), findsOneWidget);
  });

  testWidgets('Registration checks password confirmation before signing in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = await _openLogin(tester);
    await tester.ensureVisible(find.text('Create an account'));
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    await _enterField(tester, 'Full name', '  Anika Rao  ');
    await _enterField(tester, 'Email address', 'worker@example.test');
    await _enterField(tester, 'Password', 'test-password');
    await _enterField(tester, 'Confirm password', 'wrong');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords don’t match.'), findsOneWidget);
    expect(auth.registeredEmail, isNull);

    await _enterField(tester, 'Confirm password', 'test-password');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(auth.registeredEmail, 'worker@example.test');
    expect(auth.registeredName, 'Anika Rao');
    expect(find.text('My tasks'), findsOneWidget);
  });

  testWidgets(
    'Password reset reuses the typed email and confirms the request',
    (tester) async {
      final auth = await _openLogin(tester);
      await _enterField(tester, 'Email address', 'worker@example.test');
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Reset your password'), findsOneWidget);
      expect(find.text('worker@example.test'), findsOneWidget);

      await tester.tap(find.text('Send reset link'));
      await tester.pumpAndSettle();
      expect(auth.resetEmail, 'worker@example.test');
      expect(
        find.textContaining('If an account uses that email'),
        findsOneWidget,
      );
      expect(find.text('Back to login'), findsOneWidget);
    },
  );

  testWidgets('Continue with Google follows a successful session to My tasks', (
    tester,
  ) async {
    final profiles = _TestUserProfileRepository()..requireName = true;
    final auth = await _openLogin(tester, userProfiles: profiles);
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(auth.googleUsed, isTrue);
    expect(profiles.session?.loginType, AuthLoginType.google);
    expect(profiles.session?.name, 'Google Worker');
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('Complete your profile'), findsNothing);
  });

  testWidgets('Google sign-in explains how to keep an existing password', (
    tester,
  ) async {
    final auth = await _openLogin(tester);
    auth.nextFailure = AuthFailure.linkGoogleFirst;

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('then choose Link Google in Settings'),
      findsOneWidget,
    );
    expect(find.text('My tasks'), findsNothing);
  });
  testWidgets('Existing accounts without a name can complete their profile', (
    tester,
  ) async {
    final profiles = _TestUserProfileRepository()..requireName = true;
    await _launchApp(
      tester,
      _TestThemePreferences(ThemePreference.light),
      userProfiles: profiles,
    );

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(profiles.session?.loginType, AuthLoginType.emailPassword);
    await _enterField(tester, 'Full name', ' Existing Worker ');
    await tester.ensureVisible(find.text('Save name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save name'));
    await tester.pumpAndSettle();
    expect(profiles.submittedName, 'Existing Worker');
    expect(find.text('Complete your profile'), findsNothing);
  });
  testWidgets('An existing session syncs the user profile and can retry', (
    tester,
  ) async {
    final profiles = _TestUserProfileRepository()..failNextSync = true;
    await _launchApp(
      tester,
      _TestThemePreferences(ThemePreference.light),
      userProfiles: profiles,
    );

    expect(profiles.requestedIds, ['test-user']);
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('Couldn’t sync your account setup.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(profiles.requestedIds, ['test-user', 'test-user']);
    expect(find.text('Couldn’t sync your account setup.'), findsNothing);
  });

  testWidgets(
    'Tasks can be added, viewed, edited, completed, reopened, and deleted',
    (tester) async {
      final tasks = _TestTaskRepository();
      addTearDown(tasks.close);
      final sync = Completer<void>();
      tasks.nextCreate = sync;
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        tasks: tasks,
      );
      expect(tasks.watchedUid, 'test-user');

      await tester.tap(find.text('New task'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a task title.'), findsOneWidget);

      await _enterField(tester, 'Task title', 'Deliver client files');
      await _enterField(tester, 'Description', 'Include the source files.');
      final dateButton = find.textContaining('Due date ·');
      await tester.ensureVisible(dateButton);
      await tester.tap(dateButton);
      await tester.pumpAndSettle();
      final datePicker = find.byType(DatePickerDialog);
      final localizations = MaterialLocalizations.of(
        tester.element(datePicker),
      );
      await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
      await tester.pumpAndSettle();
      final dueDate = localizations.formatCompactDate(DateTime(2027, 1, 15));
      await tester.enterText(
        find.descendant(of: datePicker, matching: find.byType(TextFormField)),
        dueDate,
      );
      await tester.tap(find.text(localizations.okButtonLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Medium'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('High').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save task'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(find.text('Deliver client files'), findsOneWidget);
      expect(find.text('High priority'), findsOneWidget);
      expect(find.textContaining(dueDate), findsOneWidget);
      expect(
        find.byTooltip('Task changes are waiting to sync.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('task-sync-progress')), findsOneWidget);
      sync.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('task-sync-progress')), findsNothing);

      await tester.tap(find.text('Deliver client files'));
      await tester.pumpAndSettle();
      expect(find.text('Include the source files.'), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Include the source files.'), findsOneWidget);
      await _enterField(tester, 'Task title', 'Send client files');
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);

      if (find.text('Delete').evaluate().isEmpty) {
        await tester.tap(find.text('Send client files'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Delete'), findsOneWidget);
      final taskTitle = find.text('Send client files');
      await tester.ensureVisible(taskTitle);
      await tester.drag(taskTitle, const Offset(-420, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete task?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Send client files'), findsOneWidget);

      await tester.drag(taskTitle, const Offset(-420, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete task'));
      await tester.pumpAndSettle();
      expect(find.text('Send client files'), findsNothing);
      expect(find.text('Big gigs start here.'), findsOneWidget);
    },
  );

  testWidgets(
    'Priority and completion filters combine without changing due-date order',
    (tester) async {
      tester.view.physicalSize = const Size(800, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tasks = _TestTaskRepository([
        _testTask(
          'Later high',
          dueDate: DateTime(2026, 12, 30),
          priority: TaskPriority.high,
        ),
        _testTask(
          'Soon low',
          dueDate: DateTime(2026, 12, 18),
          priority: TaskPriority.low,
        ),
        _testTask(
          'Done high',
          dueDate: DateTime(2026, 12, 22),
          priority: TaskPriority.high,
          completed: true,
        ),
      ]);
      addTearDown(tasks.close);
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        tasks: tasks,
      );

      expect(
        tester.getTopLeft(find.text('Soon low')).dy,
        lessThan(tester.getTopLeft(find.text('Done high')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Done high')).dy,
        lessThan(tester.getTopLeft(find.text('Later high')).dy),
      );
      final status = find.byType(DropdownButton<TaskStatus>);
      final priority = find.byType(DropdownButton<TaskPriority>);
      expect(tester.getTopLeft(status).dy, tester.getTopLeft(priority).dy);
      await _selectTaskFilter<TaskPriority>(tester, 'High');
      expect(find.text('Soon low'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Done high')).dy,
        lessThan(tester.getTopLeft(find.text('Later high')).dy),
      );

      await _selectTaskFilter<TaskStatus>(tester, 'Completed');
      expect(find.text('Done high'), findsOneWidget);
      expect(find.text('Later high'), findsNothing);

      await _selectTaskFilter<TaskStatus>(tester, 'All');
      expect(find.text('Later high'), findsOneWidget);
      expect(
        tester.widget<DropdownButton<TaskPriority>>(priority).value,
        TaskPriority.high,
      );

      await _selectTaskFilter<TaskStatus>(tester, 'Completed');
      await _selectTaskFilter<TaskPriority>(tester, 'Low');
      expect(find.text('No tasks match these filters'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Soon low'), findsOneWidget);
      expect(find.text('Done high'), findsOneWidget);
      expect(find.text('Later high'), findsOneWidget);
      expect(tester.widget<DropdownButton<TaskStatus>>(status).value, isNull);
      expect(
        tester.widget<DropdownButton<TaskPriority>>(priority).value,
        isNull,
      );
    },
  );

  test(
    'Due-date groups use the locale week and keep Tomorrow across week boundaries',
    () {
      final dates = [
        for (var day = 16; day <= 21; day++)
          _testTask(
            'Task $day',
            dueDate: DateTime(2026, 12, day),
            priority: TaskPriority.medium,
          ),
      ];
      final groups = groupTasksByDuePeriod(
        dates,
        today: DateTime(2026, 12, 17),
        firstDayOfWeekIndex: 1,
      );
      expect(groups[TaskDuePeriod.pastDates], [dates[0]]);
      expect(groups[TaskDuePeriod.today], [dates[1]]);
      expect(groups[TaskDuePeriod.tomorrow], [dates[2]]);
      expect(groups[TaskDuePeriod.thisWeek], [dates[3], dates[4]]);
      expect(groups[TaskDuePeriod.later], [dates[5]]);

      final sundayStart = groupTasksByDuePeriod(
        dates,
        today: DateTime(2026, 12, 19),
        firstDayOfWeekIndex: 0,
      );
      expect(sundayStart[TaskDuePeriod.tomorrow], [dates[4]]);
      expect(sundayStart[TaskDuePeriod.thisWeek], isNull);
      expect(sundayStart[TaskDuePeriod.later], [dates[5]]);
    },
  );

  testWidgets(
    'Search matches task titles and descriptions within the selected filters',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.now();
      final tasks = _TestTaskRepository([
        _testTask(
          'Send invoices',
          dueDate: now,
          priority: TaskPriority.high,
          description: 'For the studio',
        ),
        _testTask(
          'Studio pickup',
          dueDate: DateTime(now.year, now.month, now.day + 1),
          priority: TaskPriority.low,
        ),
      ]);
      addTearDown(tasks.close);
      await _launchApp(
        tester,
        _TestThemePreferences(ThemePreference.light),
        tasks: tasks,
      );
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);

      final search = find.byKey(const ValueKey('task-search'));
      await tester.enterText(search, ' STUDIO ');
      await tester.pumpAndSettle();
      expect(find.text('Send invoices'), findsOneWidget);
      expect(find.text('Studio pickup'), findsOneWidget);

      await _selectTaskFilter<TaskPriority>(tester, 'High');
      expect(find.text('Send invoices'), findsOneWidget);
      expect(find.text('Studio pickup'), findsNothing);

      await tester.enterText(search, 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No tasks match your search'), findsOneWidget);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(find.text('Send invoices'), findsOneWidget);
      expect(find.text('Studio pickup'), findsNothing);
    },
  );
}

Future<void> _selectTaskFilter<T>(WidgetTester tester, String option) async {
  await tester.tap(find.byType(DropdownButton<T>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void _disableTestAnimations(WidgetTester tester) {
  final dispatcher = tester.binding.platformDispatcher;
  dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
}

Future<_TestAuthRepository> _openLogin(
  WidgetTester tester, {
  UserProfileRepository? userProfiles,
}) async {
  _disableTestAnimations(tester);
  final auth = _TestAuthRepository(signedIn: false);
  addTearDown(auth.close);
  await _launchApp(
    tester,
    _TestThemePreferences(ThemePreference.light),
    auth: auth,
    userProfiles: userProfiles,
  );
  expect(find.text('Welcome back'), findsOneWidget);
  return auth;
}

Future<void> _enterField(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Future<void> _launchApp(
  WidgetTester tester,
  ThemePreferences preferences, {
  OnboardingPreferences? onboarding,
  AuthRepository? auth,
  UserProfileRepository? userProfiles,
  TaskRepository? tasks,
  NotificationCubit? notifications,
  SharedListRepository? sharedLists,
}) async {
  final initial = await preferences.load();
  final onboardingPreferences =
      onboarding ?? _TestOnboardingPreferences(complete: true);
  final complete = await onboardingPreferences.isComplete();
  await tester.pumpWidget(
    GigFireApp(
      themePreferences: preferences,
      initialPreference: initial,
      onboardingPreferences: onboardingPreferences,
      onboardingComplete: complete,
      authRepository: auth ?? _TestAuthRepository(),
      userProfiles: userProfiles ?? _TestUserProfileRepository(),
      tasks: tasks ?? _TestTaskRepository(),
      notifications: notifications,
      sharedLists: sharedLists,
    ),
  );
  await tester.pumpAndSettle();
}

class _TestSharedListRepository implements SharedListRepository {
  static const code = 'AbCdEf1234567890GhIj';
  final _lists = <String, SharedTaskList>{};
  final _tasks = <String, _TestTaskRepository>{};
  final _changes = StreamController<List<SharedTaskList>>.broadcast();
  bool revoked = false;

  @override
  Stream<List<SharedTaskList>> watchLists(String uid) async* {
    yield _lists.values.toList();
    yield* _changes.stream;
  }

  @override
  Stream<SharedTaskList?> watchList(String uid, String listId) =>
      Stream.value(_lists[listId]);

  @override
  TaskRepository tasksFor(String listId) =>
      _tasks.putIfAbsent(listId, _TestTaskRepository.new);

  @override
  Future<String> createList(String uid, String name) async {
    _lists['crew'] = SharedTaskList(
      id: 'crew',
      name: name,
      ownerUid: uid,
      members: {uid: 'Worker'},
    );
    _changes.add(_lists.values.toList());
    return 'crew';
  }

  @override
  Future<void> renameList(String listId, String name) async {
    final list = _lists[listId]!;
    _lists[listId] = SharedTaskList(
      id: listId,
      name: name,
      ownerUid: list.ownerUid,
      members: list.members,
    );
    _changes.add(_lists.values.toList());
  }

  @override
  Future<SharedListInvite> createInvite(String uid, String listId) async =>
      (code: code, expiresAt: DateTime.now().add(const Duration(hours: 24)));

  @override
  Future<void> revokeInvite(String code) async => revoked = true;

  @override
  Future<String> joinList(String uid, String code) async {
    if (code != _TestSharedListRepository.code) {
      throw const InvalidSharedInvite();
    }
    _lists['dispatch'] = SharedTaskList(
      id: 'dispatch',
      name: 'Dispatch',
      ownerUid: 'another-user',
      members: {uid: 'Worker', 'another-user': 'Organizer'},
    );
    _changes.add(_lists.values.toList());
    return 'dispatch';
  }

  @override
  Future<void> removeMember(String listId, String memberUid) async {
    if (memberUid == 'test-user') _lists.remove(listId);
    _changes.add(_lists.values.toList());
  }

  Future<void> close() async {
    for (final tasks in _tasks.values) {
      await tasks.close();
    }
    await _changes.close();
  }
}

class _TestNotificationGateway implements NotificationGateway {
  final taps = StreamController<void>.broadcast();
  final welcomes = <String>[];
  int permissionRequests = 0;
  bool allowed = false;
  bool grantWhenAsked = true;
  String? uid;
  Map<int, DueReminder> reminders = {};

  @override
  Stream<void> get opened => taps.stream;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed = grantWhenAsked;
  }

  @override
  Future<void> sendSignInWelcome(String uid) async {
    welcomes.add(uid);
  }

  @override
  Future<void> reconcileReminders({
    required String? uid,
    required Map<int, DueReminder> reminders,
    required Set<int> knownDays,
    required bool authoritative,
  }) async {
    this.uid = uid;
    this.reminders = reminders;
  }

  @override
  Future<void> close() => taps.close();
}

class _TestReminderPreferences implements ReminderPreferences {
  final minutes = <String, int>{};

  @override
  Future<int?> readMinute(String uid) async => minutes[uid];

  @override
  Future<void> saveMinute(String uid, int? minute) async {
    if (minute == null) {
      minutes.remove(uid);
    } else {
      minutes[uid] = minute;
    }
  }
}

GigTask _testTask(
  String title, {
  required DateTime dueDate,
  required TaskPriority priority,
  String description = '',
  bool completed = false,
}) => GigTask(
  id: title,
  details: (
    title: title,
    description: description,
    dueDate: dueDate,
    priority: priority,
  ),
  completed: completed,
);

class _TestTaskRepository implements TaskRepository {
  _TestTaskRepository([List<GigTask> initial = const []])
    : _tasks = {for (final task in initial) task.id: task};

  final Map<String, GigTask> _tasks;
  final _changes = StreamController<TaskFeed>.broadcast();
  String? watchedUid;
  Completer<void>? nextCreate;
  bool _creating = false;

  TaskFeed get _feed => (
    tasks: _tasks.values.toList()
      ..sort((a, b) => a.details.dueDate.compareTo(b.details.dueDate)),
    fromCache: false,
    hasPendingWrites: _creating,
  );

  @override
  Stream<TaskFeed> watchTasks(String uid) async* {
    watchedUid = uid;
    yield _feed;
    yield* _changes.stream;
  }

  @override
  Future<void> createTask(String uid, TaskDetails details) async {
    final id = details.title;
    _tasks[id] = GigTask(id: id, details: details, completed: false);
    _creating = nextCreate != null && !nextCreate!.isCompleted;
    _changes.add(_feed);
    await nextCreate?.future;
    _creating = false;
    _changes.add(_feed);
  }

  @override
  Future<void> updateTask(
    String uid,
    String taskId,
    TaskDetails details,
  ) async {
    _tasks[taskId] = GigTask(
      id: taskId,
      details: details,
      completed: _tasks[taskId]!.completed,
    );
    _changes.add(_feed);
  }

  @override
  Future<void> setCompleted(String uid, String taskId, bool completed) async {
    _tasks[taskId] = GigTask(
      id: taskId,
      details: _tasks[taskId]!.details,
      completed: completed,
    );
    _changes.add(_feed);
  }

  @override
  Future<void> deleteTask(String uid, String taskId) async {
    _tasks.remove(taskId);
    _changes.add(_feed);
  }

  Future<void> close() => _changes.close();
}

class _TestAuthRepository implements AuthRepository {
  _TestAuthRepository({this.signedIn = true});

  final _changes = StreamController<bool>.broadcast();
  bool signedIn;
  bool googleUsed = false;
  bool googleLinked = false;
  bool passwordLinked = true;
  AuthFailure? nextFailure;
  String? loginEmail;
  String? registeredEmail;
  String? registeredName;
  String? resetEmail;
  String? newPassword;

  @override
  Stream<String?> watchUserId() async* {
    yield signedIn ? 'test-user' : null;
    yield* _changes.stream.map((value) => value ? 'test-user' : null);
  }

  @override
  Future<AuthProfileSession> readProfileSession(String uid) async => (
    uid: uid,
    email: loginEmail ?? registeredEmail ?? 'worker@example.test',
    photoUrl: googleUsed ? 'https://example.test/google-worker.jpg' : null,
    loginType: googleUsed ? AuthLoginType.google : AuthLoginType.emailPassword,
    name: googleUsed ? 'Google Worker' : registeredName,
    authenticatedAt: DateTime.utc(2026, 12, 16),
  );

  @override
  Future<void> signIn({required String email, required String password}) async {
    loginEmail = email;
    if (nextFailure case final AuthFailure failure) {
      nextFailure = null;
      throw AuthException(failure);
    }
    _setSignedIn(true);
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    registeredEmail = email;
    registeredName = name;
    _setSignedIn(true);
  }

  @override
  Future<void> signInWithGoogle() async {
    if (nextFailure case final AuthFailure failure) {
      nextFailure = null;
      throw AuthException(failure);
    }
    googleUsed = true;
    googleLinked = true;
    _setSignedIn(true);
  }

  @override
  Future<AccountSignInMethods> readSignInMethods() async => (
    email: loginEmail ?? registeredEmail ?? 'worker@example.test',
    emailVerified: false,
    passwordLinked: passwordLinked,
    googleLinked: googleLinked,
  );

  @override
  Future<bool> linkGoogle() async => googleLinked = true;

  @override
  Future<bool> setEmailPassword(String password) async {
    newPassword = password;
    return passwordLinked = true;
  }

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> sendPasswordReset(String email) async {
    resetEmail = email;
  }

  @override
  Future<void> signOut() async => _setSignedIn(false);

  void _setSignedIn(bool value) {
    signedIn = value;
    _changes.add(value);
  }

  Future<void> close() => _changes.close();
}

class _TestUserProfileRepository implements UserProfileRepository {
  final requestedIds = <String>[];
  bool failNextSync = false;
  bool requireName = false;
  AuthProfileSession? session;
  String? submittedName;

  @override
  Stream<String?> watchPhotoUrl(String uid) => Stream.value(null);

  @override
  Future<void> uploadProfilePhoto(String uid, Uint8List bytes) async {}

  @override
  Future<UserProfileSyncResult> syncLogin(
    AuthProfileSession session, {
    String? name,
  }) async {
    requestedIds.add(session.uid);
    this.session = session;
    submittedName = name;
    if (failNextSync) {
      failNextSync = false;
      throw Exception('Firestore temporarily unavailable');
    }
    if (requireName && session.name == null && name == null) {
      return UserProfileSyncResult.nameRequired;
    }
    return UserProfileSyncResult.saved;
  }
}

class _TestOnboardingPreferences implements OnboardingPreferences {
  _TestOnboardingPreferences({required this.complete});

  bool complete;
  bool failNextSave = false;

  @override
  Future<bool> isComplete() async => complete;

  @override
  Future<void> markComplete() async {
    if (failNextSave) {
      failNextSave = false;
      throw Exception('Storage unavailable');
    }
    complete = true;
  }
}

class _TestAsyncPreferences extends Fake implements SharedPreferencesAsync {
  final _values = <String, String>{};

  @override
  Future<String?> getString(String key) async => _values[key];

  @override
  Future<void> setString(String key, String value) async {
    _values[key] = value;
  }
}

class _TestThemePreferences implements ThemePreferences {
  _TestThemePreferences(this.preference);

  ThemePreference preference;

  @override
  Future<ThemePreference> load() async => preference;

  @override
  Future<void> save(ThemePreference preference) async {
    this.preference = preference;
  }
}
