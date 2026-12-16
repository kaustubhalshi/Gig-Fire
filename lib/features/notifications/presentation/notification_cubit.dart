import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../tasks/domain/task_repository.dart';
import '../domain/due_reminder.dart';

typedef NotificationState = ({
  bool allowed,
  bool busy,
  int? reminderMinute,
  String? error,
});

class NotificationCubit extends Cubit<NotificationState> {
  NotificationCubit(this._gateway, this._preferences, this._tasks)
    : super((allowed: false, busy: true, reminderMinute: null, error: null));

  final NotificationGateway _gateway;
  final ReminderPreferences _preferences;
  final TaskRepository _tasks;
  final _knownDays = <int>{};
  String? _uid;
  bool _bound = false;
  TaskFeed? _feed;
  StreamSubscription<TaskFeed>? _subscription;
  Future<void> _jobs = Future.value();

  Stream<void> get opened => _gateway.opened;

  Future<void> setAccount(String? uid) {
    if (_bound && _uid == uid) return Future.value();
    final justSignedIn = _bound && _uid == null && uid != null;
    _bound = true;
    _uid = uid;
    final subscription = _subscription;
    _subscription = null;
    unawaited(subscription?.cancel());
    _feed = null;
    _knownDays.clear();
    emit((allowed: false, busy: true, reminderMinute: null, error: null));

    return _enqueue(uid, () async {
      var allowed = await _gateway.isAllowed();
      if (isClosed || uid != _uid) return;
      if (justSignedIn && !allowed) {
        allowed = await _gateway.requestPermission();
      }
      final minute = uid == null ? null : await _preferences.readMinute(uid);
      if (isClosed || uid != _uid) return;
      emit((
        allowed: allowed,
        busy: false,
        reminderMinute: minute,
        error: null,
      ));
      _watchTasks();
      await _syncReminders();
    });
  }

  Future<void> refresh() {
    if (!_bound) return Future.value();
    final uid = _uid;
    return _enqueue(uid, () async {
      final allowed = await _gateway.isAllowed();
      final minute = uid == null ? null : await _preferences.readMinute(uid);
      if (isClosed || uid != _uid) return;
      emit((
        allowed: allowed,
        busy: false,
        reminderMinute: minute,
        error: null,
      ));
      _watchTasks();
      await _syncReminders();
    });
  }

  Future<void> allowNotifications() => _changeSettings(requestPermission: true);

  Future<void> setReminder(int? minute) => _changeSettings(
    requestPermission: minute != null,
    changeReminder: true,
    minute: minute,
  );

  Future<void> _changeSettings({
    required bool requestPermission,
    bool changeReminder = false,
    int? minute,
  }) {
    final uid = _uid;
    if (uid == null || state.busy) return Future.value();
    emit((
      allowed: state.allowed,
      busy: true,
      reminderMinute: state.reminderMinute,
      error: null,
    ));
    return _enqueue(uid, () async {
      final allowed = requestPermission
          ? await _gateway.requestPermission()
          : state.allowed;
      if (isClosed || uid != _uid) return;
      if (changeReminder && (allowed || minute == null)) {
        await _preferences.saveMinute(uid, minute);
      }
      final storedMinute = await _preferences.readMinute(uid);
      if (isClosed || uid != _uid) return;
      emit((
        allowed: allowed,
        busy: false,
        reminderMinute: storedMinute,
        error: requestPermission && !allowed
            ? 'Allow GigFire notifications in Android Settings.'
            : null,
      ));
      _watchTasks();
      await _syncReminders();
    });
  }

  Future<String?> pushToken() async {
    final token = await _gateway.pushToken();
    if (!isClosed) await refresh();
    return token;
  }

  void _watchTasks() {
    final uid = _uid;
    if (uid == null || state.reminderMinute == null || !state.allowed) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _feed = null;
      _knownDays.clear();
      return;
    }
    _subscription ??= _tasks
        .watchTasks(uid)
        .listen(
          (feed) {
            if (uid != _uid || isClosed) return;
            _feed = feed;
            _knownDays.addAll(
              feed.tasks.map((task) => reminderDayId(task.details.dueDate)),
            );
            unawaited(_enqueue(uid, _syncReminders));
          },
          onError: (Object _) {
            if (uid != _uid || isClosed) return;
            emit((
              allowed: state.allowed,
              busy: false,
              reminderMinute: state.reminderMinute,
              error: 'Couldn’t refresh reminders from your task list.',
            ));
          },
          onDone: () {
            if (uid == _uid) _subscription = null;
          },
        );
  }

  Future<void> _syncReminders() {
    final minute = state.reminderMinute;
    final uid = state.allowed && minute != null ? _uid : null;
    final feed = _feed;
    return _gateway.reconcileReminders(
      uid: uid,
      reminders: uid != null && minute != null && feed != null
          ? planDueReminders(
              feed.tasks,
              today: DateTime.now(),
              minuteOfDay: minute,
            )
          : const {},
      knownDays: Set.of(_knownDays),
      authoritative: feed?.fromCache == false,
    );
  }

  Future<void> _enqueue(String? uid, Future<void> Function() work) {
    _jobs = _jobs.then((_) async {
      if (isClosed || uid != _uid) return;
      try {
        await work();
      } on Exception {
        if (!isClosed && uid == _uid) {
          emit((
            allowed: state.allowed,
            busy: false,
            reminderMinute: state.reminderMinute,
            error: 'Couldn’t update notifications. Try again.',
          ));
        }
      }
    });
    return _jobs;
  }

  @override
  Future<void> close() async {
    final closed = super.close();
    await _subscription?.cancel();
    await _jobs;
    await _gateway.close();
    await closed;
  }
}
