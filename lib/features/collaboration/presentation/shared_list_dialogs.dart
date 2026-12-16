import 'package:flutter/material.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
import '../domain/shared_list_repository.dart';

Future<String?> askForSharedListName(BuildContext context, {String? name}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ListInputDialog(
      title: name == null ? 'New shared list' : 'Rename list',
      label: 'List name',
      action: name == null ? 'Create list' : 'Save name',
      maxLength: maxSharedListNameLength,
      initialValue: name ?? '',
      validate: (value) => value.isEmpty ? 'Enter a list name.' : null,
    ),
  );
}

Future<String?> askForInviteCode(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => _ListInputDialog(
    title: 'Join a shared list',
    label: 'Invite code',
    action: 'Join list',
    maxLength: 24,
    validate: (value) => RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(value)
        ? null
        : 'Enter the 20-character invite code.',
  ),
);

class _ListInputDialog extends StatefulWidget {
  const _ListInputDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.maxLength,
    required this.validate,
    this.initialValue = '',
  });

  final String title;
  final String label;
  final String action;
  final int maxLength;
  final String initialValue;
  final String? Function(String) validate;

  @override
  State<_ListInputDialog> createState() => _ListInputDialogState();
}

class _ListInputDialogState extends State<_ListInputDialog> {
  final _form = GlobalKey<FormState>();
  late final _value = TextEditingController(text: widget.initialValue);

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop(_value.text.trim());
    }
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GigDialog(
      title: widget.title,
      icon: widget.label == 'Invite code'
          ? Icons.key_rounded
          : Icons.edit_outlined,
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _value,
          autofocus: true,
          autocorrect: false,
          maxLength: widget.maxLength,
          decoration: gigFieldDecoration(
            context,
            label: widget.label,
            counterText: '',
          ),
          validator: (value) => widget.validate(value?.trim() ?? ''),
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        GigButton(onPressed: _submit, label: widget.action),
      ],
    );
  }
}
