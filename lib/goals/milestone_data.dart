class MilestoneData {
  MilestoneData({
    this.id,
    required this.goalId,
    required this.title,
    required this.description,
    required this.position,
    required this.targetDate,
    this.status = 'pending',
  });

  int? id;
  int goalId;
  String title;
  String description;
  int position;
  DateTime targetDate;
  String status;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goalId': goalId,
      'title': title,
      'description': description,
      'position': position,
      'targetDate': targetDate.toIso8601String(),
      'status': status,
    };
  }

  factory MilestoneData.fromMap(Map<String, dynamic> map) {
    return MilestoneData(
      id: map['id'] as int?,
      goalId: map['goalId'] as int,
      title: map['title'] as String,
      description: map['description'] as String? ?? '',
      position: map['position'] as int,
      targetDate: DateTime.parse(map['targetDate'] as String),
      status: map['status'] as String? ?? 'pending',
    );
  }
}
