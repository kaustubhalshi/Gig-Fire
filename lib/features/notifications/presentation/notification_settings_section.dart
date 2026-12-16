import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/due_reminder.dart';
import 'notification_cubit.dart';

class NotificationSettingsSection extends StatelessWidget {
  const NotificationSettingsSection({super.key});

  Future<void> _pickTime(BuildContext context, int minute) async {
    final notifications = context.read<NotificationCubit>();
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (context.mounted && selected != null) {
      await notifications.setReminder(selected.hour * 60 + selected.minute);
    }
  }

  Future<void> _copyToken(BuildContext context) async {
    var message = 'Couldn’t get the FCM test token.';
    try {
      final token = await context.read<NotificationCubit>().pushToken();
      if (!context.mounted) return;
      if (token != null) {
        await Clipboard.setData(ClipboardData(text: token));
        message = 'FCM test token copied.';
      }
    } on Exception {
      // Keep the error available for users who want to retry.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifications = context.read<NotificationCubit>();

    return BlocBuilder<NotificationCubit, NotificationState>(
      builder: (context, state) {
        final minute = state.reminderMinute;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Notifications', style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 12),
            Card.outlined(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (!state.allowed)
                    ListTile(
                      enabled: !state.busy,
                      leading: const Icon(Icons.notifications_outlined),
                      title: const Text('Allow notifications'),
                      onTap: notifications.allowNotifications,
                    ),
                  SwitchListTile(
                    secondary: const Icon(Icons.event_available_outlined),
                    title: const Text('Due-date reminders'),
                    subtitle: const Text(
                      'One reminder on days with unfinished tasks due',
                    ),
                    value: minute != null,
                    onChanged: state.busy
                        ? null
                        : (enabled) => notifications.setReminder(
                            enabled ? defaultReminderMinute : null,
                          ),
                  ),
                  if (minute != null)
                    ListTile(
                      enabled: !state.busy,
                      leading: const Icon(Icons.schedule_outlined),
                      title: const Text('Reminder time'),
                      trailing: Text(
                        TimeOfDay(
                          hour: minute ~/ 60,
                          minute: minute % 60,
                        ).format(context),
                      ),
                      onTap: () => _pickTime(context, minute),
                    ),
                  if (kDebugMode)
                    ListTile(
                      enabled: !state.busy,
                      leading: const Icon(Icons.content_copy_outlined),
                      title: const Text('Copy FCM test token'),
                      onTap: () => _copyToken(context),
                    ),
                ],
              ),
            ),
            if (state.error case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
