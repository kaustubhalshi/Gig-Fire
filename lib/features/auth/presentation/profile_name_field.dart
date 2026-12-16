import 'package:flutter/material.dart';

import '../domain/user_profile_repository.dart';

class ProfileNameField extends StatelessWidget {
  const ProfileNameField({
    required this.controller,
    required this.enabled,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      autofillHints: const [AutofillHints.name],
      decoration: const InputDecoration(
        labelText: 'Full name',
        border: OutlineInputBorder(),
      ),
      validator: (value) {
        final name = value?.trim() ?? '';
        if (name.isEmpty) return 'Enter your name.';
        if (name.length > maxProfileNameLength) {
          return 'Enter up to $maxProfileNameLength characters.';
        }
        return null;
      },
      onFieldSubmitted: (_) => onSubmitted?.call(),
    );
  }
}
