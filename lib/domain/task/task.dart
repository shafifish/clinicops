/// Task model for FR6. Plain Dart, no Flutter.
library;

/// SRS v2.2 FR6: priority is Low, Medium or High.
enum TaskPriority { low, medium, high }

/// SRS v2.2 FR6: a task is Pending, In Progress or Done.
enum TaskStatus { pending, inProgress, done }

/// Why a draft task cannot be saved (FR6 exceptions).
enum TaskProblem {
  missingTitle,
  missingDueDate,
  missingAssignee,
}

extension TaskProblemMessage on TaskProblem {
  String get message => switch (this) {
        TaskProblem.missingTitle => 'Enter a task title',
        TaskProblem.missingDueDate => 'Choose a due date',
        TaskProblem.missingAssignee => 'Choose who the task is for',
      };
}

extension TaskPriorityLabel on TaskPriority {
  /// The wording used on screen and in the AI payload.
  String get label => switch (this) {
        TaskPriority.low => 'Low',
        TaskPriority.medium => 'Medium',
        TaskPriority.high => 'High',
      };
}

extension TaskStatusLabel on TaskStatus {
  String get label => switch (this) {
        TaskStatus.pending => 'Pending',
        TaskStatus.inProgress => 'In Progress',
        TaskStatus.done => 'Done',
      };
}

/// One task (FR6).
///
/// [assignee] is shown in the task list but never reaches the AI, because
/// [toAiRow] only exposes the allow-listed fields (NFR12).
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.assignee,
    required this.due,
    required this.priority,
    this.status = TaskStatus.pending,
    this.description,
  });

  final String id;
  final String title;
  final String assignee;

  /// The day the task is due. Time of day is ignored.
  final DateTime due;
  final TaskPriority priority;
  final TaskStatus status;
  final String? description;

  /// Anything not Done still needs doing, so it belongs in a handover (FR7)
  /// and in reports (FR8).
  bool get isUnfinished => status != TaskStatus.done;

  /// Overdue means unfinished and due before [today] (FR6 acceptance
  /// criterion 3).
  ///
  /// [today] is passed in rather than read from the clock so the rule can be
  /// tested, and so nothing is pinned to a fixed date.
  bool isOverdueOn(DateTime today) {
    if (!isUnfinished) return false;
    final startOfToday = DateTime(today.year, today.month, today.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    return dueDay.isBefore(startOfToday);
  }

  /// Overdue as of right now. For screens, which have no test clock to pass.
  /// Tests should use [isOverdueOn] so they do not depend on today's date.
  bool get isOverdue => isOverdueOn(DateTime.now());

  /// The status as the SRS spells it, for screens that show plain text.
  /// Saves every widget writing `task.status.label`.
  String get statusLabel => status.label;

  /// Checks a draft before it is saved. Empty list means it can be saved.
  ///
  /// FR6 names a missing title or due date as the exceptions; acceptance
  /// criterion 1 also requires an assignee, so all three are checked.
  static List<TaskProblem> validate({
    required String title,
    required DateTime? due,
    required String assignee,
  }) {
    return [
      if (title.trim().isEmpty) TaskProblem.missingTitle,
      if (due == null) TaskProblem.missingDueDate,
      if (assignee.trim().isEmpty) TaskProblem.missingAssignee,
    ];
  }

  /// The row sent to the AI payload builder.
  ///
  /// The keys must stay exactly `AiPayloadBuilder.taskKeys`. `due` is passed
  /// as a DateTime so the builder formats it the same way everywhere.
  Map<String, Object?> toAiRow() => {
        'title': title,
        'status': status.label,
        'due': due,
        'priority': priority.label,
      };

  Task copyWith({
    String? title,
    String? assignee,
    DateTime? due,
    TaskPriority? priority,
    TaskStatus? status,
    String? description,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      assignee: assignee ?? this.assignee,
      due: due ?? this.due,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      description: description ?? this.description,
    );
  }
}

/// Unfinished tasks, soonest due first. Used by handovers (FR7) and reports.
List<Task> unfinishedFirstByDue(Iterable<Task> tasks) {
  final open = tasks.where((t) => t.isUnfinished).toList();
  open.sort((a, b) => a.due.compareTo(b.due));
  return open;
}
