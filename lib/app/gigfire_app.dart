import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/domain/user_profile_repository.dart';
import '../features/auth/presentation/bloc/auth_session_cubit.dart';
import '../features/collaboration/domain/shared_list_repository.dart';
import '../features/notifications/presentation/notification_cubit.dart';
import '../features/onboarding/domain/onboarding_preferences.dart';
import '../features/onboarding/presentation/bloc/onboarding_bloc.dart';
import '../features/settings/domain/theme_preferences.dart';
import '../features/settings/presentation/bloc/theme_bloc.dart';
import '../features/tasks/domain/task_repository.dart';
import 'app_router.dart';
import 'app_theme.dart';

class GigFireApp extends StatefulWidget {
  const GigFireApp({
    required this.themePreferences,
    required this.initialPreference,
    required this.onboardingPreferences,
    required this.onboardingComplete,
    required this.authRepository,
    required this.userProfiles,
    required this.tasks,
    this.sharedLists,
    this.notifications,
    super.key,
  });

  final ThemePreferences themePreferences;
  final ThemePreference initialPreference;
  final OnboardingPreferences onboardingPreferences;
  final bool onboardingComplete;
  final AuthRepository authRepository;
  final UserProfileRepository userProfiles;
  final TaskRepository tasks;
  final SharedListRepository? sharedLists;
  final NotificationCubit? notifications;

  @override
  State<GigFireApp> createState() => _GigFireAppState();
}

class _GigFireAppState extends State<GigFireApp> {
  final _router = createAppRouter();
  AppLifecycleListener? _notificationLifecycle;
  StreamSubscription<void>? _notificationTaps;

  @override
  void initState() {
    super.initState();
    if (widget.notifications case final notifications?) {
      _notificationLifecycle = AppLifecycleListener(
        onResume: notifications.refresh,
      );
      _notificationTaps = notifications.opened.listen((_) => _router.go('/'));
    }
  }

  @override
  void dispose() {
    _notificationLifecycle?.dispose();
    unawaited(_notificationTaps?.cancel());
    unawaited(widget.notifications?.close());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.authRepository),
        RepositoryProvider.value(value: widget.userProfiles),
        RepositoryProvider.value(value: widget.tasks),
        if (widget.sharedLists case final sharedLists?)
          RepositoryProvider.value(value: sharedLists),
      ],
      child: MultiBlocProvider(
        providers: [
          if (widget.notifications case final notifications?)
            BlocProvider.value(value: notifications),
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
          BlocProvider(
            create: (_) =>
                AuthSessionCubit(widget.authRepository, widget.userProfiles),
          ),
        ],
        child: MultiBlocListener(
          listeners: [
            BlocListener<OnboardingBloc, OnboardingStatus>(
              listenWhen: (_, status) => status == OnboardingStatus.complete,
              listener: (_, _) => _router.refresh(),
            ),
            BlocListener<AuthSessionCubit, AuthSessionState>(
              listenWhen: (previous, current) =>
                  previous.status != current.status,
              listener: (_, _) => _router.refresh(),
            ),
            if (widget.notifications case final notifications?)
              BlocListener<AuthSessionCubit, AuthSessionState>(
                listener: (context, state) {
                  if (state.status != AuthSessionStatus.checking) {
                    unawaited(
                      notifications.setAccount(
                        context.read<AuthSessionCubit>().uid,
                      ),
                    );
                  }
                },
              ),
          ],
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
      ),
    );
  }
}
