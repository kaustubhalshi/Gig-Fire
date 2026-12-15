import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/onboarding/domain/onboarding_preferences.dart';
import '../features/onboarding/presentation/bloc/onboarding_bloc.dart';
import '../features/settings/domain/theme_preferences.dart';
import '../features/settings/presentation/bloc/theme_bloc.dart';
import 'app_router.dart';
import 'app_theme.dart';

class GigFireApp extends StatefulWidget {
  const GigFireApp({
    required this.themePreferences,
    required this.initialPreference,
    required this.onboardingPreferences,
    required this.onboardingComplete,
    super.key,
  });

  final ThemePreferences themePreferences;
  final ThemePreference initialPreference;
  final OnboardingPreferences onboardingPreferences;
  final bool onboardingComplete;

  @override
  State<GigFireApp> createState() => _GigFireAppState();
}

class _GigFireAppState extends State<GigFireApp> {
  final _router = createAppRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => ThemeBloc(
            widget.themePreferences,
            initialPreference: widget.initialPreference,
          ),
        ),
        BlocProvider(
          create: (_) => OnboardingBloc(
            widget.onboardingPreferences,
            initiallyComplete: widget.onboardingComplete,
          ),
        ),
      ],
      child: BlocListener<OnboardingBloc, OnboardingStatus>(
        listenWhen: (_, status) => status == OnboardingStatus.complete,
        listener: (_, _) => _router.refresh(),
        child: BlocSelector<ThemeBloc, ThemeState, ThemePreference>(
          selector: (state) => state.preference,
          builder: (context, preference) {
            return MaterialApp.router(
              title: 'GigFire',
              debugShowCheckedModeBanner: false,
              routerConfig: _router,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: switch (preference) {
                ThemePreference.system => ThemeMode.system,
                ThemePreference.light => ThemeMode.light,
                ThemePreference.dark => ThemeMode.dark,
              },
            );
          },
        ),
      ),
    );
  }
}
