class GoalData {
  GoalData({
    this.id,
    required this.title,
    required this.description,
    required this.createdAt,
    required this.targetDate,
    this.status = 'active',
    this.progress = 0,
  });

  int? id;
  String title;
  String description;
  DateTime createdAt;
  DateTime targetDate;
  String status;
  double progress;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'targetDate': targetDate.toIso8601String(),
      'status': status,
      'progress': progress,
    };
  }

  factory GoalData.fromMap(Map<String, dynamic> map) {
    return GoalData(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String? ?? '',
      createdAt: DateTime.parse(map['createdAt'] as String),
      targetDate: DateTime.parse(map['targetDate'] as String),
      status: map['status'] as String? ?? 'active',
      progress: (map['progress'] as num?)?.toDouble() ?? 0,
    );
  }
}
