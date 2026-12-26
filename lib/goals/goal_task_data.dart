class GoalTaskData {
  GoalTaskData({
    this.id,
    required this.goalId,
    required this.milestoneId,
    required this.title,
    required this.description,
    required this.dueDate,
    this.priority = 'medium',
    this.isCompleted = false,
  });

  int? id;
  int goalId;
  int milestoneId;
  String title;
  String description;
  DateTime dueDate;
  String priority;
  bool isCompleted;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goalId': goalId,
      'milestoneId': milestoneId,
      'title': title,
      'description': description,
      'dueDate': dueDate.toIso8601String(),
      'priority': priority,
      'isCompleted': isCompleted ? 1 : 0,
    };
  }

  factory GoalTaskData.fromMap(Map<String, dynamic> map) {
    return GoalTaskData(
      id: map['id'] as int?,
      goalId: map['goalId'] as int,
      milestoneId: map['milestoneId'] as int,
      title: map['title'] as String,
      description: map['description'] as String? ?? '',
      dueDate: DateTime.parse(map['dueDate'] as String),
      priority: map['priority'] as String? ?? 'medium',
      isCompleted: (map['isCompleted'] as num?) == 1,
    );
  }
}
