import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/domain/user_profile_repository.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import 'bloc/account_settings_cubit.dart';

class AccountSettingsSection extends StatelessWidget {
  const AccountSettingsSection({required this.uid, super.key});

  final String uid;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AccountSettingsCubit(
        context.read<AuthRepository>(),
        context.read<UserProfileRepository>(),
        uid,
      )..load(),
      child: const _AccountSettingsContent(),
    );
  }
}

class _AccountSettingsContent extends StatelessWidget {
  const _AccountSettingsContent();

  @override
  Widget build(BuildContext context) {
    final account = context.read<AccountSettingsCubit>();
    final profileReady = context.select(
      (AuthSessionCubit session) =>
          session.state.profile == UserProfileStatus.ready,
    );

    return BlocBuilder<AccountSettingsCubit, AccountSettingsState>(
      builder: (context, state) {
        final methods = state.methods;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GigSectionTitle('Account'),
            const SizedBox(height: 12),
            GigPanel(
              child: Column(
                children: [
                  GigTile(
                    leading: StreamBuilder<String?>(
                      stream: account.photoUrl,
                      builder: (context, snapshot) => CircleAvatar(
                        foregroundImage: switch (snapshot.data) {
                          final url? => NetworkImage(url),
                          null => null,
                        },
                        onForegroundImageError: snapshot.data == null
                            ? null
                            : (_, _) {},
                        child: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    title: methods?.email ?? 'Profile',
                  ),
                  GigTile(
                    icon: Icons.photo_camera_outlined,
                    title: 'Change photo',
                    enabled: profileReady && !state.busy,
                    onTap: account.changePhoto,
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                  if (methods != null) ...[
                    const Divider(height: 1),
                    GigTile(
                      enabled: !state.busy && !methods.googleLinked,
                      onTap: methods.googleLinked ? null : account.linkGoogle,
                      icon: Icons.link_rounded,
                      title: methods.googleLinked
                          ? 'Google linked'
                          : 'Link Google',
                      subtitle: methods.googleLinked
                          ? null
                          : 'Use Google with this GigFire account',
                    ),
                    if (methods.googleLinked)
                      GigTile(
                        enabled: !state.busy,
                        icon: Icons.password_rounded,
                        title: methods.passwordLinked
                            ? 'Change email password'
                            : 'Set email password',
                        onTap: () async {
                          final password = await showDialog<String>(
                            context: context,
                            builder: (_) => const _PasswordDialog(),
                          );
                          if (password != null && context.mounted) {
                            await account.setPassword(password);
                          }
                        },
                      ),
                    if (methods.passwordLinked &&
                        !methods.emailVerified &&
                        !methods.googleLinked)
                      GigTile(
                        enabled: !state.busy,
                        icon: Icons.mark_email_unread_outlined,
                        title: 'Send verification email',
                        onTap: account.verifyEmail,
                      ),
                  ],
                  if (state.busy)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: GigLoading('Updating your account'),
                    ),
                ],
              ),
            ),
            if (state.message case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: GigFeedback(message, error: state.failed),
              ),
            if (state.failed && methods == null)
              TextButton(
                onPressed: account.load,
                child: const Text('Try again'),
              ),
          ],
        );
      },
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _form = GlobalKey<FormState>();
  String _password = '';

  @override
  Widget build(BuildContext context) {
    return GigDialog(
      title: 'Set email password',
      icon: Icons.lock_outline_rounded,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Choose a password, then confirm your Google account to save it.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              obscureText: true,
              decoration: gigFieldDecoration(context, label: 'New password'),
              textInputAction: TextInputAction.next,
              onChanged: (value) => _password = value,
              validator: (value) => (value ?? '').length < 6
                  ? 'Use at least 6 characters.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              obscureText: true,
              decoration: gigFieldDecoration(
                context,
                label: 'Confirm new password',
              ),
              validator: (value) =>
                  value != _password ? 'Passwords must match.' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        GigButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.of(context).pop(_password);
            }
          },
          label: 'Save password',
        ),
      ],
    );
  }
}
