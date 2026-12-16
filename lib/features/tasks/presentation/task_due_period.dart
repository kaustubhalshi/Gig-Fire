import '../domain/task.dart';

enum TaskDuePeriod {
  pastDates('Past dates'),
  today('Today'),
  tomorrow('Tomorrow'),
  thisWeek('This week'),
  later('Later');

  const TaskDuePeriod(this.label);

  final String label;
}

Map<TaskDuePeriod, List<GigTask>> groupTasksByDuePeriod(
  Iterable<GigTask> tasks, {
  required DateTime today,
  required int firstDayOfWeekIndex,
}) {
  final startOfToday = DateTime(today.year, today.month, today.day);
  final startOfTomorrow = DateTime(today.year, today.month, today.day + 1);
  final dayOfWeek = today.weekday % DateTime.daysPerWeek;
  final daysSinceWeekStart =
      (dayOfWeek - firstDayOfWeekIndex) % DateTime.daysPerWeek;
  final nextWeek = DateTime(
    today.year,
    today.month,
    today.day + DateTime.daysPerWeek - daysSinceWeekStart,
  );
  final groups = <TaskDuePeriod, List<GigTask>>{};

  for (final task in tasks) {
    final date = task.details.dueDate;
    final day = DateTime(date.year, date.month, date.day);
    final period = switch (day) {
      _ when day.isBefore(startOfToday) => TaskDuePeriod.pastDates,
      _ when day == startOfToday => TaskDuePeriod.today,
      _ when day == startOfTomorrow => TaskDuePeriod.tomorrow,
      _ when day.isBefore(nextWeek) => TaskDuePeriod.thisWeek,
      _ => TaskDuePeriod.later,
    };
    groups.putIfAbsent(period, () => []).add(task);
  }

  return groups;
}
