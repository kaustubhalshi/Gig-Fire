import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gigfire/app/gigfire_app.dart';
import 'package:gigfire/features/onboarding/domain/onboarding_preferences.dart';
import 'package:gigfire/features/settings/domain/theme_preferences.dart';

void main() {
  testWidgets('GigFire opens with the selected light palette', (tester) async {
    final preferences = _TestThemePreferences(ThemePreference.light);
    await _launchApp(tester, preferences);

    expect(find.text('GigFire'), findsOneWidget);
    expect(find.text('My tasks'), findsOneWidget);
    expect(find.text('No tasks yet'), findsOneWidget);

    final theme = Theme.of(tester.element(find.text('My tasks')));
    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.primary, const Color(0xFFFF7F5C));
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF3FAF7));
  });

  testWidgets('Settings changes the theme and saves it across launches', (
    tester,
  ) async {
    final preferences = _TestThemePreferences(ThemePreference.light);
    await _launchApp(tester, preferences);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(preferences.preference, ThemePreference.dark);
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

  testWidgets('System default follows platform brightness', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);

    await _launchApp(tester, _TestThemePreferences(ThemePreference.system));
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
}

Future<void> _launchApp(
  WidgetTester tester,
  ThemePreferences preferences, {
  OnboardingPreferences? onboarding,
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
    ),
  );
  await tester.pumpAndSettle();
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
