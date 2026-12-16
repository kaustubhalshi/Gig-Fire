enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);

  final String label;
}

typedef TaskDetails = ({
  String title,
  String description,
  DateTime dueDate,
  TaskPriority priority,
});

class GigTask {
  const GigTask({
    required this.id,
    required this.details,
    required this.completed,
  });

  final String id;
  final TaskDetails details;
  final bool completed;
}
