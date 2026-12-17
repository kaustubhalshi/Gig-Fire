import '../../tasks/domain/task.dart';

const defaultReminderMinute = 9 * 60;

typedef DueReminder = ({DateTime at, int taskCount});

int reminderDayId(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

Map<int, DueReminder> planDueReminders(
  Iterable<GigTask> tasks, {
  required DateTime today,
  required int minuteOfDay,
}) {
  final firstDay = reminderDayId(today);
  final reminders = <int, DueReminder>{};
  for (final task in tasks) {
    final due = task.details.dueDate;
    final day = reminderDayId(due);
    if (task.completed || day < firstDay) continue;

    reminders.update(
      day,
      (reminder) => (at: reminder.at, taskCount: reminder.taskCount + 1),
      ifAbsent: () => (
        at: DateTime(
          due.year,
          due.month,
          due.day,
          minuteOfDay ~/ 60,
          minuteOfDay % 60,
        ),
        taskCount: 1,
      ),
    );
  }
  return reminders;
}

abstract interface class NotificationGateway {
  Stream<void> get opened;

  Future<bool> isAllowed();

  Future<bool> requestPermission();

  Future<void> sendSignInWelcome(String uid);

  Future<void> reconcileReminders({
    required String? uid,
    required Map<int, DueReminder> reminders,
    required Set<int> knownDays,
    required bool authoritative,
  });

  Future<void> close();
}

abstract interface class ReminderPreferences {
  Future<int?> readMinute(String uid);

  Future<void> saveMinute(String uid, int? minute);
}
