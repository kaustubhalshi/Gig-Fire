import 'package:flutter/material.dart';

import '../domain/task.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final GigTask task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final details = task.details;
    final day = MaterialLocalizations.of(
      context,
    ).formatCompactDate(details.dueDate);
    final overdue =
        !task.completed &&
        DateUtils.dateOnly(
          details.dueDate,
        ).isBefore(DateUtils.dateOnly(DateTime.now()));
    final (badge, onBadge) = switch (details.priority) {
      TaskPriority.low => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      TaskPriority.medium => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      TaskPriority.high => (colors.errorContainer, colors.onErrorContainer),
    };

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await onDelete();
        // The Firestore stream removes the row after the confirmed delete.
        return false;
      },
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      child: Card.outlined(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: PageStorageKey(task.id),
          shape: const Border(),
          tilePadding: const EdgeInsetsDirectional.fromSTEB(8, 4, 16, 4),
          leading: Checkbox(
            value: task.completed,
            semanticLabel: task.completed
                ? 'Mark ${details.title} incomplete'
                : 'Mark ${details.title} complete',
            onChanged: (completed) {
              if (completed != null) onToggle(completed);
            },
          ),
          title: Text(
            details.title,
            style: theme.textTheme.titleMedium?.copyWith(
              decoration: task.completed ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: badge,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    child: Text(
                      '${details.priority.label} priority',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onBadge,
                      ),
                    ),
                  ),
                ),
                Text(
                  overdue ? 'Overdue · $day' : 'Due $day',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: overdue ? colors.error : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            if (details.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  details.description,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
