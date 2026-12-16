import 'package:flutter/material.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
import '../../../shared/presentation/widgets/page_content.dart';
import '../domain/task.dart';

class TaskEditorPage extends StatefulWidget {
  const TaskEditorPage({this.task, super.key});

  final GigTask? task;

  @override
  State<TaskEditorPage> createState() => _TaskEditorPageState();
}

class _TaskEditorPageState extends State<TaskEditorPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.details.title);
  late final _description = TextEditingController(
    text: widget.task?.details.description,
  );
  late DateTime _dueDate =
      widget.task?.details.dueDate ?? DateUtils.dateOnly(DateTime.now());
  late TaskPriority _priority =
      widget.task?.details.priority ?? TaskPriority.medium;

  Future<void> _pickDueDate() async {
    final date = await showDatePicker(
      context: context,
      helpText: 'Choose due date',
      initialDate: _dueDate,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (date != null && mounted) setState(() => _dueDate = date);
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop<TaskDetails>((
      title: _title.text.trim(),
      description: _description.text.trim(),
      dueDate: _dueDate,
      priority: _priority,
    ));
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dueDate = MaterialLocalizations.of(
      context,
    ).formatCompactDate(_dueDate);

    return Scaffold(
      appBar: GigPageBar(
        title: Text(widget.task == null ? 'New task' : 'Edit task'),
      ),
      body: PageContent(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GigPanel(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const GigSectionTitle('Task details'),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: gigFieldDecoration(
                        context,
                        label: 'Task title',
                        icon: Icons.edit_outlined,
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter a task title.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _description,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 3,
                      maxLines: 6,
                      decoration: gigFieldDecoration(
                        context,
                        label: 'Description',
                        multiline: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GigPanel(
                child: Column(
                  children: [
                    GigTile(
                      title: 'Due date · $dueDate',
                      icon: Icons.calendar_today_outlined,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _pickDueDate,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: DropdownButtonFormField<TaskPriority>(
                        initialValue: _priority,
                        isExpanded: true,
                        decoration: gigFieldDecoration(
                          context,
                          label: 'Priority',
                          icon: Icons.flag_outlined,
                        ),
                        items: [
                          for (final priority in TaskPriority.values)
                            DropdownMenuItem(
                              value: priority,
                              child: Text(priority.label),
                            ),
                        ],
                        onChanged: (priority) {
                          if (priority != null) _priority = priority;
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GigButton(
                label: 'Save task',
                icon: Icons.check_rounded,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
