import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/task.dart';
import '../../domain/task_repository.dart';

enum TaskStatus { incomplete, completed }

typedef TaskFilters = ({TaskPriority? priority, TaskStatus? status});

class TaskWriteIssue {
  const TaskWriteIssue(this.message, this.retry);

  final String message;
  final Future<void> Function() retry;
}

class TaskListState {
  const TaskListState({
    this.feed,
    this.filters = (priority: null, status: null),
    this.query = '',
    this.loadFailed = false,
    this.pendingWrites = 0,
    this.writeIssue,
  });

  final TaskFeed? feed;
  final TaskFilters filters;
  final String query;
  final bool loadFailed;
  final int pendingWrites;
  final TaskWriteIssue? writeIssue;

  bool get isFiltered => filters.priority != null || filters.status != null;
  bool get hasQuery => query.trim().isNotEmpty;
  bool get isSyncing => pendingWrites > 0 || feed?.hasPendingWrites == true;

  List<GigTask> get visibleTasks {
    final tasks = feed?.tasks ?? const <GigTask>[];
    final search = query.trim().toLowerCase();
    if (!isFiltered && search.isEmpty) return tasks;

    return [
      for (final task in tasks)
        if ((filters.priority == null ||
                task.details.priority == filters.priority) &&
            (filters.status == null ||
                task.completed == (filters.status == TaskStatus.completed)) &&
            (search.isEmpty ||
                task.details.title.toLowerCase().contains(search) ||
                task.details.description.toLowerCase().contains(search)))
          task,
    ];
  }

  TaskListState copyWith({
    TaskFeed? feed,
    TaskFilters? filters,
    String? query,
    bool? loadFailed,
    int? pendingWrites,
    TaskWriteIssue? writeIssue,
  }) => TaskListState(
    feed: feed ?? this.feed,
    filters: filters ?? this.filters,
    query: query ?? this.query,
    loadFailed: loadFailed ?? this.loadFailed,
    pendingWrites: pendingWrites ?? this.pendingWrites,
    writeIssue: writeIssue ?? this.writeIssue,
  );
}

class TaskListCubit extends Cubit<TaskListState> {
  TaskListCubit(this._repository, this._uid) : super(const TaskListState()) {
    _watchTasks();
  }

  final TaskRepository _repository;
  final String _uid;
  StreamSubscription<TaskFeed>? _subscription;

  void _watchTasks() {
    _subscription = _repository
        .watchTasks(_uid)
        .listen(
          (feed) => emit(state.copyWith(feed: feed, loadFailed: false)),
          onError: (Object error) => emit(state.copyWith(loadFailed: true)),
        );
  }

  Future<void> retryLoading() async {
    if (!state.loadFailed) return;
    emit(state.copyWith(loadFailed: false));
    await _subscription?.cancel();
    if (!isClosed) _watchTasks();
  }

  void filterByPriority(TaskPriority? priority) => emit(
    state.copyWith(filters: (priority: priority, status: state.filters.status)),
  );

  void filterByStatus(TaskStatus? status) => emit(
    state.copyWith(filters: (priority: state.filters.priority, status: status)),
  );

  void clearFilters() =>
      emit(state.copyWith(filters: (priority: null, status: null)));

  void search(String query) => emit(state.copyWith(query: query));

  Future<void> save(TaskDetails details, {String? taskId}) => _write(
    () => taskId == null
        ? _repository.createTask(_uid, details)
        : _repository.updateTask(_uid, taskId, details),
    'Couldn’t save the task.',
  );

  Future<void> setCompleted(String taskId, bool completed) => _write(
    () => _repository.setCompleted(_uid, taskId, completed),
    'Couldn’t update the task status.',
  );

  Future<void> delete(String taskId) => _write(
    () => _repository.deleteTask(_uid, taskId),
    'Couldn’t delete the task.',
  );

  Future<void> _write(Future<void> Function() operation, String message) async {
    if (isClosed) return;
    emit(state.copyWith(pendingWrites: state.pendingWrites + 1));
    try {
      await operation();
    } on Exception {
      if (!isClosed) {
        emit(
          state.copyWith(
            writeIssue: TaskWriteIssue(
              message,
              () => _write(operation, message),
            ),
          ),
        );
      }
    } finally {
      if (!isClosed) {
        emit(state.copyWith(pendingWrites: state.pendingWrites - 1));
      }
    }
  }

  @override
  Future<void> close() async {
    final cancellation = _subscription?.cancel();
    final closed = super.close();
    await cancellation;
    await closed;
  }
}
