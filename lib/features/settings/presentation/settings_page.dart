import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/page_content.dart';
import '../domain/theme_preferences.dart';
import 'bloc/theme_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageContent(
        child: BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
              ],
            );
          },
        ),
      ),
    );
  }
}
