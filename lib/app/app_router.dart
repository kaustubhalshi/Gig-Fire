import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_form_page.dart';
import '../features/auth/presentation/auth_video_shell.dart';
import '../features/auth/presentation/bloc/auth_action_bloc.dart';
import '../features/auth/presentation/bloc/auth_session_cubit.dart';
import '../features/collaboration/domain/shared_list_repository.dart';
import '../features/collaboration/presentation/shared_lists_page.dart';
import '../features/collaboration/presentation/shared_task_list_page.dart';
import '../features/onboarding/presentation/bloc/onboarding_bloc.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tasks/presentation/task_list_page.dart';
import '../shared/presentation/widgets/gigfire_components.dart';
import '../shared/presentation/widgets/gigfire_wordmark.dart';

const _settingsRouteName = 'settings';
const _sharedListsRouteName = 'shared-lists';
const _sharedListRouteName = 'shared-list';
const _onboardingPath = '/onboarding';
const _sessionPath = '/session';
const _loginPath = '/login';
const _registerPath = '/register';
const _resetPath = '/reset-password';

GoRouter createAppRouter() {
  return GoRouter(
    redirect: (context, state) {
      final complete =
          context.read<OnboardingBloc>().state == OnboardingStatus.complete;
      final location = state.matchedLocation;
      if (!complete) {
        return location == _onboardingPath ? null : _onboardingPath;
      }

      final session = context.read<AuthSessionCubit>().state.status;
      final atAuth =
          location == _loginPath ||
          location == _registerPath ||
          location == _resetPath;
      return switch (session) {
        AuthSessionStatus.checking =>
          location == _sessionPath ? null : _sessionPath,
        AuthSessionStatus.signedOut => atAuth ? null : _loginPath,
        AuthSessionStatus.signedIn =>
          atAuth || location == _onboardingPath || location == _sessionPath
              ? '/'
              : null,
      };
    },
    routes: [
      GoRoute(
        path: _onboardingPath,
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: _sessionPath,
        builder: (context, state) => const Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GigFireWordmark(),
                SizedBox(height: 20),
                GigLoading('Restoring session'),
              ],
            ),
          ),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthVideoShell(child: child),
        routes: [
          GoRoute(
            path: _loginPath,
            builder: (context, state) => _withAuthActions(
              AuthFormPage(
                mode: AuthFormMode.login,
                onAlternate: () => context.go(_registerPath),
                onForgotPassword: (email) =>
                    context.push(_resetPath, extra: email),
              ),
            ),
          ),
          GoRoute(
            path: _registerPath,
            builder: (context, state) => _withAuthActions(
              AuthFormPage(
                mode: AuthFormMode.register,
                onAlternate: () => context.go(_loginPath),
              ),
            ),
          ),
          GoRoute(
            path: _resetPath,
            builder: (context, state) => _withAuthActions(
              AuthFormPage(
                mode: AuthFormMode.reset,
                initialEmail: state.extra is String
                    ? state.extra as String
                    : '',
                onAlternate: () => context.go(_loginPath),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => TaskListPage(
          actions: [
            if (context.read<SharedListRepository?>() != null)
              IconButton(
                tooltip: 'Shared lists',
                onPressed: () => context.goNamed(_sharedListsRouteName),
                icon: const Icon(Icons.groups_outlined),
              ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.goNamed(_settingsRouteName),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        routes: [
          GoRoute(
            path: 'settings',
            name: _settingsRouteName,
            builder: (context, state) => const SettingsPage(),
          ),
          GoRoute(
            path: 'shared-lists',
            name: _sharedListsRouteName,
            builder: (context, state) => SharedListsPage(
              onOpenList: (listId) => context.goNamed(
                _sharedListRouteName,
                pathParameters: {'listId': listId},
              ),
            ),
            routes: [
              GoRoute(
                path: ':listId',
                name: _sharedListRouteName,
                builder: (context, state) => SharedTaskListPage(
                  listId: state.pathParameters['listId']!,
                  onLeave: () => context.goNamed(_sharedListsRouteName),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

Widget _withAuthActions(Widget child) => BlocProvider(
  create: (context) => AuthActionBloc(context.read<AuthRepository>()),
  child: child,
);
