import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_wordmark.dart';
import '../domain/auth_repository.dart';
import 'auth_failure_message.dart';
import 'bloc/auth_action_bloc.dart';
import 'profile_name_field.dart';

enum AuthFormMode { login, register, reset }

class AuthFormPage extends StatefulWidget {
  const AuthFormPage({
    required this.mode,
    required this.onAlternate,
    this.onForgotPassword,
    this.initialEmail = '',
    super.key,
  });

  final AuthFormMode mode;
  final VoidCallback onAlternate;
  final ValueChanged<String>? onForgotPassword;
  final String initialEmail;

  @override
  State<AuthFormPage> createState() => _AuthFormPageState();
}

class _AuthFormPageState extends State<AuthFormPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _showPassword = false;
  bool _showConfirmation = false;

  bool get _register => widget.mode == AuthFormMode.register;
  bool get _reset => widget.mode == AuthFormMode.reset;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final request = _reset
        ? PasswordResetRequested(email)
        : EmailAuthRequested(
            email: email,
            password: _password.text,
            registrationName: _register ? _name.text.trim() : null,
          );
    context.read<AuthActionBloc>().add(request);
  }

  void _continueWithGoogle() {
    FocusScope.of(context).unfocus();
    context.read<AuthActionBloc>().add(const GoogleAuthRequested());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = context.watch<AuthActionBloc>().state;
    final busy = state.status == AuthActionStatus.busy;
    final title = switch (widget.mode) {
      AuthFormMode.login => 'Welcome back',
      AuthFormMode.register => 'Create your account',
      AuthFormMode.reset => 'Reset your password',
    };
    final submitLabel = switch (widget.mode) {
      AuthFormMode.login => 'Log in',
      AuthFormMode.register => 'Create account',
      AuthFormMode.reset =>
        state.status == AuthActionStatus.succeeded
            ? 'Send another link'
            : 'Send reset link',
    };

    return PopScope(
      canPop: !busy,
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (viewport.maxHeight - 48)
                  .clamp(0, double.infinity)
                  .toDouble(),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Theme(
                        data: theme.copyWith(
                          textTheme: theme.textTheme.apply(
                            bodyColor: Colors.white,
                            displayColor: Colors.white,
                          ),
                        ),
                        child: const GigFireWordmark(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                        child: AutofillGroup(
                          onDisposeAction: AutofillContextAction.cancel,
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                if (_reset) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Enter the email address you use for GigFire.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                if (_register) ...[
                                  ProfileNameField(
                                    controller: _name,
                                    enabled: !busy,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                _emailField(enabled: !busy),
                                if (!_reset) ...[
                                  const SizedBox(height: 12),
                                  _passwordField(enabled: !busy),
                                  if (_register) ...[
                                    const SizedBox(height: 12),
                                    _passwordField(
                                      enabled: !busy,
                                      confirmation: true,
                                    ),
                                  ] else
                                    Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => widget.onForgotPassword
                                                  ?.call(_email.text.trim()),
                                        child: const Text('Forgot password?'),
                                      ),
                                    ),
                                ],
                                if (state.failure
                                    case final AuthFailure failure) ...[
                                  const SizedBox(height: 12),
                                  _AuthFeedback(
                                    text: authFailureMessage(failure),
                                  ),
                                ],
                                if (_reset &&
                                    state.status ==
                                        AuthActionStatus.succeeded) ...[
                                  const SizedBox(height: 12),
                                  const _AuthFeedback(
                                    text:
                                        'If an account uses that email, a password reset link is on its way.',
                                    isError: false,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 50),
                                  ),
                                  child: Text(
                                    busy ? 'Please wait…' : submitLabel,
                                  ),
                                ),
                                if (!_reset) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      const Expanded(child: Divider()),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          'or',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                      const Expanded(child: Divider()),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _GoogleButton(
                                    onPressed: busy
                                        ? null
                                        : _continueWithGoogle,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Already have an email password? Link Google in Settings first.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (!_reset)
                                      Text(
                                        _register
                                            ? 'Already have an account?'
                                            : 'New to GigFire?',
                                      ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : widget.onAlternate,
                                      child: Text(
                                        _reset
                                            ? 'Back to login'
                                            : (_register
                                                  ? 'Log in'
                                                  : 'Create an account'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailField({required bool enabled}) {
    return TextFormField(
      controller: _email,
      enabled: enabled,
      keyboardType: TextInputType.emailAddress,
      textInputAction: _reset ? TextInputAction.done : TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration(
        labelText: 'Email address',
        border: OutlineInputBorder(),
      ),
      onFieldSubmitted: _reset ? (_) => _submit() : null,
      validator: (value) {
        final email = value?.trim() ?? '';
        if (email.isEmpty) return 'Enter your email address.';
        if (!RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)) {
          return 'Enter a valid email address.';
        }
        return null;
      },
    );
  }

  Widget _passwordField({required bool enabled, bool confirmation = false}) {
    final visible = confirmation ? _showConfirmation : _showPassword;
    final lastField = confirmation || !_register;
    final name = confirmation ? 'confirm password' : 'password';

    return TextFormField(
      enabled: enabled,
      controller: confirmation ? _confirmation : _password,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: lastField ? TextInputAction.done : TextInputAction.next,
      autofillHints: [
        _register ? AutofillHints.newPassword : AutofillHints.password,
      ],
      obscureText: !visible,
      autocorrect: false,
      enableSuggestions: false,
      onFieldSubmitted: lastField ? (_) => _submit() : null,
      decoration: InputDecoration(
        labelText: confirmation ? 'Confirm password' : 'Password',
        border: const OutlineInputBorder(),
        helperText: _register && !confirmation ? 'At least 6 characters' : null,
        suffixIcon: IconButton(
          onPressed: enabled
              ? () => setState(() {
                  if (confirmation) {
                    _showConfirmation = !visible;
                  } else {
                    _showPassword = !visible;
                  }
                })
              : null,
          tooltip: visible ? 'Hide $name' : 'Show $name',
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
      validator: (value) {
        final password = value ?? '';
        if (password.isEmpty) {
          return confirmation
              ? 'Confirm your password.'
              : 'Enter your password.';
        }
        if (confirmation && password != _password.text) {
          return 'Passwords don’t match.';
        }
        if (_register && !confirmation && password.length < 6) {
          return 'Use at least 6 characters.';
        }
        return null;
      },
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        backgroundColor: dark ? const Color(0xFF131314) : Colors.white,
        foregroundColor: dark
            ? const Color(0xFFE3E3E3)
            : const Color(0xFF1F1F1F),
        side: BorderSide(
          color: dark ? const Color(0xFF8E918F) : const Color(0xFF747775),
        ),
      ),
      icon: Image.asset(
        'assets/auth/google_logo.png',
        width: 18,
        height: 18,
        excludeFromSemantics: true,
      ),
      label: const Text('Continue with Google'),
    );
  }
}

class _AuthFeedback extends StatelessWidget {
  const _AuthFeedback({required this.text, this.isError = true});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isError ? colors.errorContainer : colors.secondaryContainer,
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isError
                  ? colors.onErrorContainer
                  : colors.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}
