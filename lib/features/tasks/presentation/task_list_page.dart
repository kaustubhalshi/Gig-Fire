import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../shared/presentation/widgets/gigfire_components.dart';
import '../../auth/presentation/bloc/auth_session_cubit.dart';
import '../../auth/presentation/profile_name_field.dart';
import '../domain/task.dart';
import '../domain/task_repository.dart';
import 'bloc/task_list_cubit.dart';
import 'task_card.dart';
import 'task_due_period.dart';
import 'task_editor_page.dart';
import 'task_home_widgets.dart';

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
      builder: (context) => GigDialog(
        title: 'Delete task?',
        icon: Icons.delete_outline_rounded,
        content: Text('“${task.details.title}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          GigButton(
            label: 'Delete task',
            style: GigButtonStyle.danger,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) unawaited(tasks.delete(task.id));
  }

  @override
  Widget build(BuildContext context) {
    final personal = widget.personal;
    return Scaffold(
      appBar: TaskHomeBar(
        title: personal ? null : const Text('Shared list'),
        actions: [
          BlocSelector<TaskListCubit, TaskListState, bool>(
            selector: (state) => state.isSyncing,
            builder: (context, syncing) => SizedBox(
              width: syncing ? 28 : 0,
              child: syncing ? const TaskHomeSync() : null,
            ),
          ),
          ...widget.actions,
        ],
      ),
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : TaskHomeCreateButton(onPressed: () => _openEditor(context)),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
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
                final all = state.feed?.tasks ?? const <GigTask>[];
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
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TaskHomeOverview(
                              title: widget.title,
                              today: _today,
                              total: all.length,
                              completed: all
                                  .where((task) => task.completed)
                                  .length,
                            ),
                            const SizedBox(height: 12),
                            TaskHomeSearch(
                              controller: _search,
                              onChanged: tasks.search,
                              onClear: state.query.isNotEmpty
                                  ? _clearSearch
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            if (personal) const _ProfileStatusBanner(),
                            _TaskFilters(filters: state.filters),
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
                        child: GigLoading('Loading tasks'),
                      ),
                    if (state.feed != null &&
                        visible.isEmpty &&
                        !state.loadFailed)
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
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
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TaskHomeSectionHeading(
                label: period.label,
                count: items.length,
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
                  key: PageStorageKey(task.id),
                  task: task,
                  today: _today,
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

    return TaskHomeEmpty(onCreate: () => _openEditor(context));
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
            icon: Icons.check_circle_outline_rounded,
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
            icon: Icons.flag_outlined,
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
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final T? value;
  final Map<T?, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InputDecorator(
      decoration: gigFieldDecoration(context, label: label).copyWith(
        floatingLabelBehavior: FloatingLabelBehavior.always,
        fillColor: colors.surfaceContainerLowest,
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
                child: Row(
                  children: [
                    Icon(icon, color: colors.onSurfaceVariant, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        option.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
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
