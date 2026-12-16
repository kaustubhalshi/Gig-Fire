import 'task.dart';

typedef TaskFeed = ({
  List<GigTask> tasks,
  bool fromCache,
  bool hasPendingWrites,
});

abstract interface class TaskRepository {
  /// Watches the selected task list in ascending due-date order.
  Stream<TaskFeed> watchTasks(String uid);

  Future<void> createTask(String uid, TaskDetails details);

  Future<void> updateTask(String uid, String taskId, TaskDetails details);

  Future<void> setCompleted(String uid, String taskId, bool completed);

  Future<void> deleteTask(String uid, String taskId);
}
