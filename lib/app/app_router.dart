import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/onboarding/presentation/bloc/onboarding_bloc.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tasks/presentation/task_list_page.dart';

const _settingsRouteName = 'settings';
const _onboardingPath = '/onboarding';

GoRouter createAppRouter() {
  return GoRouter(
    redirect: (context, state) {
      final complete =
          context.read<OnboardingBloc>().state == OnboardingStatus.complete;
      final atOnboarding = state.matchedLocation == _onboardingPath;
      if (!complete && !atOnboarding) return _onboardingPath;
      if (complete && atOnboarding) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: _onboardingPath,
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => TaskListPage(
          onOpenSettings: () => context.goNamed(_settingsRouteName),
        ),
        routes: [
          GoRoute(
            path: 'settings',
            name: _settingsRouteName,
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
  );
}
