import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/page_content.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/presentation/bloc/auth_action_bloc.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import '../../notifications/presentation/notification_cubit.dart';
import '../../notifications/presentation/notification_settings_section.dart';
import '../domain/theme_preferences.dart';
import 'account_settings_section.dart';
import 'bloc/theme_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uid = context.read<AuthSessionCubit>().uid;
    final hasNotifications = context.read<NotificationCubit?>() != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageContent(
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (uid != null) ...[
                  AccountSettingsSection(key: ValueKey(uid), uid: uid),
                  const SizedBox(height: 24),
                ],
                Semantics(
                  header: true,
                  child: Text('Appearance', style: theme.textTheme.titleLarge),
                ),
                const SizedBox(height: 12),
                Card.outlined(
                  clipBehavior: Clip.antiAlias,
                  child: RadioGroup<ThemePreference>(
                    groupValue: state.preference,
                    onChanged: (preference) {
                      if (preference != null) {
                        context.read<ThemeBloc>().add(
                          ThemePreferenceChanged(preference),
                        );
                      }
                    },
                    child: const Column(
                      children: [
                        RadioListTile(
                          value: ThemePreference.system,
                          title: Text('System default'),
                          subtitle: Text('Follow your device setting'),
                          secondary: Icon(Icons.settings_brightness_outlined),
                          controlAffinity: ListTileControlAffinity.trailing,
                        ),
                        RadioListTile(
                          value: ThemePreference.light,
                          title: Text('Light'),
                          secondary: Icon(Icons.light_mode_outlined),
                          controlAffinity: ListTileControlAffinity.trailing,
                        ),
                        RadioListTile(
                          value: ThemePreference.dark,
                          title: Text('Dark'),
                          secondary: Icon(Icons.dark_mode_outlined),
                          controlAffinity: ListTileControlAffinity.trailing,
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.saveFailed) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Couldn’t save your appearance setting. Try again.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (hasNotifications) ...[
                  const NotificationSettingsSection(),
                  const SizedBox(height: 24),
                ],
                const _SignOutSection(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SignOutSection extends StatelessWidget {
  const _SignOutSection();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AuthActionBloc(context.read<AuthRepository>()),
      child: BlocBuilder<AuthActionBloc, AuthActionState>(
        builder: (context, state) {
          final busy = state.status == AuthActionStatus.busy;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () => context.read<AuthActionBloc>().add(
                        const SignOutRequested(),
                      ),
                icon: const Icon(Icons.logout_rounded),
                label: Text(busy ? 'Signing out…' : 'Sign out'),
              ),
              if (state.status == AuthActionStatus.failed)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Couldn’t sign out. Try again.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
