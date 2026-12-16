import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_wordmark.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import '../../auth/presentation/profile_name_field.dart';
import '../domain/task.dart';
import '../domain/task_repository.dart';
import 'bloc/task_list_cubit.dart';
import 'task_card.dart';
import 'task_due_period.dart';
import 'task_editor_page.dart';

class TaskListPage extends StatelessWidget {
  const TaskListPage({
    this.title = 'My tasks',
    this.repository,
    this.actions = const [],
    super.key,
  });

  final String title;
  final TaskRepository? repository;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final uid = context.select((AuthSessionCubit session) => session.uid);
    if (uid == null) return const Scaffold();

    return BlocProvider(
      key: ValueKey(uid),
      create: (context) =>
          TaskListCubit(repository ?? context.read<TaskRepository>(), uid),
      child: _TaskListView(
        title: title,
        personal: repository == null,
        actions: actions,
      ),
    );
  }
}

class _TaskListView extends StatefulWidget {
  const _TaskListView({
    required this.title,
    required this.personal,
    required this.actions,
  });

  final String title;
  final bool personal;
  final List<Widget> actions;

  @override
  State<_TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends State<_TaskListView>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  late DateTime _today;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _today = DateUtils.dateOnly(DateTime.now());
    _refreshToday();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshToday();
  }

  void _refreshToday() {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    if (today != _today) setState(() => _today = today);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight = Timer(tomorrow.difference(now), _refreshToday);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _search.clear();
    context.read<TaskListCubit>().search('');
  }

  Future<void> _openEditor(BuildContext context, {GigTask? task}) async {
    final tasks = context.read<TaskListCubit>();
    final details = await Navigator.of(context).push(
      MaterialPageRoute<TaskDetails>(
        fullscreenDialog: true,
        builder: (_) => TaskEditorPage(task: task),
      ),
    );
    if (details != null && context.mounted) {
      await tasks.save(details, taskId: task?.id);
    }
  }

  Future<void> _confirmDelete(BuildContext context, GigTask task) async {
    final tasks = context.read<TaskListCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('“${task.details.title}” will be permanently deleted.'),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete task'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) unawaited(tasks.delete(task.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: widget.personal
            ? const GigFireWordmark()
            : const Text('Shared list'),
        actions: widget.actions,
      ),
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEditor(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New task'),
            ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: BlocConsumer<TaskListCubit, TaskListState>(
              listenWhen: (previous, current) =>
                  !identical(previous.writeIssue, current.writeIssue),
              listener: (context, state) {
                final issue = state.writeIssue;
                if (issue == null) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(issue.message),
                    action: SnackBarAction(
                      label: 'Retry',
                      onPressed: issue.retry,
                    ),
                  ),
                );
              },
              builder: (context, state) {
                final tasks = context.read<TaskListCubit>();
                final visible = state.visibleTasks;
                final groups = groupTasksByDuePeriod(
                  visible,
                  today: _today,
                  firstDayOfWeekIndex: MaterialLocalizations.of(
                    context,
                  ).firstDayOfWeekIndex,
                );
                return CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                widget.title,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                              ),
                            ),
                            const SizedBox(height: 16),
                            SearchBar(
                              controller: _search,
                              hintText: 'Search tasks',
                              textInputAction: TextInputAction.search,
                              leading: const Icon(Icons.search_rounded),
                              trailing: [
                                if (state.query.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: _clearSearch,
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                              ],
                              constraints: const BoxConstraints(minHeight: 52),
                              elevation: const WidgetStatePropertyAll(0),
                              backgroundColor: WidgetStatePropertyAll(
                                Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHigh,
                              ),
                              padding: const WidgetStatePropertyAll(
                                EdgeInsetsDirectional.only(start: 16, end: 6),
                              ),
                              onChanged: tasks.search,
                              onSubmitted: (_) =>
                                  FocusScope.of(context).unfocus(),
                            ),
                            const SizedBox(height: 16),
                            if (widget.personal) const _ProfileStatusBanner(),
                            _TaskFilters(filters: state.filters),
                            if (state.feed?.hasPendingWrites == true) ...[
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true,
                                child: const Text(
                                  'Task changes are waiting to sync.',
                                ),
                              ),
                            ],
                            if (state.loadFailed) ...[
                              const SizedBox(height: 12),
                              _TaskNotice(
                                icon: Icons.cloud_off_outlined,
                                message: 'Couldn’t load tasks.',
                                action: TextButton(
                                  onPressed: tasks.retryLoading,
                                  child: const Text('Retry'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (state.feed == null && !state.loadFailed)
                      const SliverToBoxAdapter(
                        child: Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading tasks',
                          ),
                        ),
                      ),
                    if (state.feed != null &&
                        visible.isEmpty &&
                        !state.loadFailed)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        sliver: SliverToBoxAdapter(
                          child: _emptyState(context, state, tasks),
                        ),
                      ),
                    for (final period in TaskDuePeriod.values)
                      if (groups[period] case final items?)
                        _taskSection(context, tasks, period, items),
                    const SliverToBoxAdapter(child: SizedBox(height: 96)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskSection(
    BuildContext context,
    TaskListCubit tasks,
    TaskDuePeriod period,
    List<GigTask> items,
  ) {
    final indexById = {
      for (var index = 0; index < items.length; index++) items[index].id: index,
    };
    final theme = Theme.of(context);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                header: true,
                child: Text(
                  period.label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: items.length,
            findChildIndexCallback: (key) =>
                key is ValueKey<String> ? indexById[key.value] : null,
            itemBuilder: (_, index) {
              final task = items[index];
              return Padding(
                key: ValueKey(task.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: TaskCard(
                  task: task,
                  onToggle: (completed) =>
                      tasks.setCompleted(task.id, completed),
                  onEdit: () => _openEditor(context, task: task),
                  onDelete: () => _confirmDelete(context, task),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _emptyState(
    BuildContext context,
    TaskListState state,
    TaskListCubit tasks,
  ) {
    if (state.hasQuery) {
      return const _TaskNotice(
        icon: Icons.search_off_rounded,
        message: 'No tasks match your search',
      );
    }
    if (state.isFiltered && state.feed!.tasks.isNotEmpty) {
      return _TaskNotice(
        icon: Icons.filter_alt_outlined,
        message: 'No tasks match these filters',
        action: TextButton(
          onPressed: tasks.clearFilters,
          child: const Text('Clear filters'),
        ),
      );
    }

    if (state.feed!.fromCache) {
      return const _TaskNotice(
        icon: Icons.cloud_off_outlined,
        message: 'No cached tasks on this device',
      );
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.filled(
      color: colors.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openEditor(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            children: [
              Transform.rotate(
                angle: -0.12,
                child: Icon(
                  Icons.edit_note_rounded,
                  color: colors.onPrimaryContainer,
                  size: 36,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Big gigs start here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: 'Caveat',
                  fontWeight: FontWeight.w700,
                  fontSize: 40,
                  height: 1,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Create your first task',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskFilters extends StatelessWidget {
  const _TaskFilters({required this.filters});

  final TaskFilters filters;

  @override
  Widget build(BuildContext context) {
    final tasks = context.read<TaskListCubit>();

    return Row(
      children: [
        Expanded(
          child: _TaskFilterDropdown<TaskStatus>(
            label: 'Status',
            value: filters.status,
            options: const {
              null: 'All',
              TaskStatus.incomplete: 'Incomplete',
              TaskStatus.completed: 'Completed',
            },
            onChanged: tasks.filterByStatus,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _TaskFilterDropdown<TaskPriority>(
            label: 'Priority',
            value: filters.priority,
            options: {
              null: 'All',
              for (final priority in TaskPriority.values.reversed)
                priority: priority.label,
            },
            onChanged: tasks.filterByPriority,
          ),
        ),
      ],
    );
  }
}

class _TaskFilterDropdown<T> extends StatelessWidget {
  const _TaskFilterDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final Map<T?, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.expand_more_rounded),
          items: [
            for (final option in options.entries)
              DropdownMenuItem<T>(
                value: option.key,
                child: Text(
                  option.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _TaskNotice extends StatelessWidget {
  const _TaskNotice({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.onPrimaryContainer,
              child: Icon(icon),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

class _ProfileStatusBanner extends StatelessWidget {
  const _ProfileStatusBanner();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<AuthSessionCubit, AuthSessionState, UserProfileStatus>(
      selector: (state) => state.profile,
      builder: (context, status) => switch (status) {
        UserProfileStatus.nameRequired ||
        UserProfileStatus.savingName ||
        UserProfileStatus.nameSaveFailed => _ProfileNamePrompt(status: status),
        UserProfileStatus.failed => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _TaskNotice(
            icon: Icons.person_outline_rounded,
            message: 'Couldn’t sync your account setup.',
            action: TextButton(
              onPressed: context.read<AuthSessionCubit>().syncUserProfile,
              child: const Text('Retry'),
            ),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _ProfileNamePrompt extends StatefulWidget {
  const _ProfileNamePrompt({required this.status});

  final UserProfileStatus status;

  @override
  State<_ProfileNamePrompt> createState() => _ProfileNamePromptState();
}

class _ProfileNamePromptState extends State<_ProfileNamePrompt> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (widget.status == UserProfileStatus.savingName ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    context.read<AuthSessionCubit>().syncUserProfile(name: _name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final saving = widget.status == UserProfileStatus.savingName;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card.outlined(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Complete your profile',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ProfileNameField(
                  controller: _name,
                  enabled: !saving,
                  onSubmitted: _save,
                ),
                if (widget.status == UserProfileStatus.nameSaveFailed) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Couldn’t save your name. Try again.',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text(saving ? 'Saving…' : 'Save name'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
