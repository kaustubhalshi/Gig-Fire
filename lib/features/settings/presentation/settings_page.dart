import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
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
    final uid = context.read<AuthSessionCubit>().uid;
    final hasNotifications = context.read<NotificationCubit?>() != null;

    return Scaffold(
      appBar: const GigPageBar(title: Text('Settings')),
      body: PageContent(
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            void chooseTheme(ThemePreference? preference) {
              if (preference != null) {
                context.read<ThemeBloc>().add(
                  ThemePreferenceChanged(preference),
                );
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (uid != null) ...[
                  AccountSettingsSection(key: ValueKey(uid), uid: uid),
                  const SizedBox(height: 24),
                ],
                const GigSectionTitle('Appearance'),
                const SizedBox(height: 12),
                GigPanel(
                  child: RadioGroup<ThemePreference>(
                    groupValue: state.preference,
                    onChanged: chooseTheme,
                    child: Column(
                      children: [
                        for (final option in const [
                          (
                            ThemePreference.system,
                            'Follow system',
                            Icons.settings_brightness_outlined,
                          ),
                          (
                            ThemePreference.light,
                            'Light',
                            Icons.light_mode_outlined,
                          ),
                          (
                            ThemePreference.dark,
                            'Dark',
                            Icons.dark_mode_outlined,
                          ),
                        ])
                          MergeSemantics(
                            child: GigTile(
                              title: option.$2,
                              icon: option.$3,
                              trailing: Radio<ThemePreference>(
                                value: option.$1,
                              ),
                              onTap: () => chooseTheme(option.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (state.saveFailed) ...[
                  const SizedBox(height: 12),
                  const GigFeedback(
                    'Couldn’t save your appearance setting. Try again.',
                    error: true,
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
              GigButton(
                onPressed: () => context.read<AuthActionBloc>().add(
                  const SignOutRequested(),
                ),
                icon: Icons.logout_rounded,
                style: GigButtonStyle.secondary,
                busy: busy,
                label: busy ? 'Signing out…' : 'Sign out',
              ),
              if (state.status == AuthActionStatus.failed) ...[
                const SizedBox(height: 8),
                const GigFeedback('Couldn’t sign out. Try again.', error: true),
              ],
            ],
          );
        },
      ),
    );
  }
}
