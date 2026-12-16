import 'package:flutter/material.dart';

import '../domain/task.dart';

class TaskCard extends StatefulWidget {
  const TaskCard({
    required this.task,
    required this.today,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final GigTask task;
  final DateTime today;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final Future<void> Function() onDelete;

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool? _expanded;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _expanded ??= PageStorage.maybeOf(context)?.readState(context) == true;
  }

  void _toggle() {
    final expanded = _expanded != true;
    setState(() => _expanded = expanded);
    PageStorage.maybeOf(context)?.writeState(context, expanded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final task = widget.task;
    final details = task.details;
    final expanded = _expanded == true;
    final date = MaterialLocalizations.of(
      context,
    ).formatCompactDate(details.dueDate);
    final overdue =
        !task.completed &&
        DateUtils.dateOnly(details.dueDate).isBefore(widget.today);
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
    final dateColor = overdue ? colors.error : colors.onSurfaceVariant;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return _TaskSwipeSurface(
      taskId: task.id,
      onDelete: widget.onDelete,
      radius: 20,
      child: Material(
        color: task.completed
            ? colors.surfaceContainerLow
            : colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            PositionedDirectional(
              top: 15,
              bottom: 15,
              start: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: task.completed
                      ? colors.outlineVariant
                      : onBadge.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const SizedBox(width: 3),
              ),
            ),
            Semantics(
              expanded: expanded,
              child: InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(6, 12, 13, 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        value: task.completed,
                        shape: const CircleBorder(),
                        semanticLabel: task.completed
                            ? 'Mark ${details.title} incomplete'
                            : 'Mark ${details.title} complete',
                        onChanged: (value) {
                          if (value != null) widget.onToggle(value);
                        },
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      details.title,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: task.completed
                                                ? colors.onSurfaceVariant
                                                : colors.onSurface,
                                            decoration: task.completed
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AnimatedRotation(
                                    turns: expanded ? 0.5 : 0,
                                    duration: duration,
                                    child: Icon(
                                      Icons.expand_more_rounded,
                                      color: colors.onSurfaceVariant,
                                      size: 21,
                                    ),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                alignment: AlignmentDirectional.topStart,
                                duration: duration,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (details.description.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          details.description,
                                          maxLines: expanded ? null : 2,
                                          overflow: expanded
                                              ? null
                                              : TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    const SizedBox(height: 9),
                                    Wrap(
                                      spacing: 9,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: badge,
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 3,
                                            ),
                                            child: Text(
                                              '${details.priority.label} priority',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: onBadge,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.event_outlined,
                                              size: 14,
                                              color: dateColor,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                overdue
                                                    ? 'Overdue · $date'
                                                    : 'Due $date',
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: dateColor,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (expanded) ...[
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 4,
                                        children: [
                                          TextButton.icon(
                                            onPressed: widget.onEdit,
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                            ),
                                            label: const Text('Edit'),
                                          ),
                                          TextButton.icon(
                                            onPressed: widget.onDelete,
                                            style: TextButton.styleFrom(
                                              foregroundColor: colors.error,
                                            ),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                            ),
                                            label: const Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskSwipeSurface extends StatelessWidget {
  const _TaskSwipeSurface({
    required this.taskId,
    required this.onDelete,
    required this.radius,
    required this.child,
  });

  final String taskId;
  final Future<void> Function() onDelete;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(taskId),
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
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      child: child,
    );
  }
}
