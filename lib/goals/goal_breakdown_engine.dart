
class GoalBreakdownEngine {
  List<GoalMilestoneDraft> generate({
    required String goalTitle,
    required String description,
    required DateTime startDate,
    required DateTime targetDate,
  }) {
    if (goalTitle.trim().isEmpty) {
      throw ArgumentError('A goal title is required.');
    }

    if (!targetDate.isAfter(startDate)) {
    throw ArgumentError('The target date must be after the start date.');
    }

    final days = targetDate.difference(startDate).inDays;

    final stages = [
      _stage(
        'Plan',
        'Define the goal and prepare a realistic approach.',
        [
          'Clarify the desired outcome',
          'Identify what is needed',
          'Create a practical action plan',
        ],
      ),
      _stage(
        'Prepare',
        'Build the foundations for achieving the goal.',
        [
          'Gather the required resources',
          'Identify possible obstacles',
          'Complete the initial preparation',
        ],
      ),
      _stage(
        'Execute',
        'Take consistent action towards the goal.',
        [
          'Start the main activities',
          'Review progress regularly',
          'Address obstacles and adjust the approach',
        ],
      ),
      _stage(
        'Review',
        'Evaluate the outcome and complete the goal.',
        [
          'Assess progress against the target',
          'Complete outstanding actions',
          'Review lessons learned',
        ],
      ),
    ];

    return List.generate(stages.length, (index) {
      final stage = stages[index];

      final milestoneStart = startDate.add(
        Duration(days: (days * index / 4).round()),
      );

      final milestoneEnd = startDate.add(
        Duration(days: (days * (index + 1) / 4).round()),
      );

      return GoalMilestoneDraft(
        title: '${stage['title']}: $goalTitle',
        description: stage['description'] as String,
        targetDate: milestoneEnd,
        tasks: (stage['tasks'] as List<String>)
            .map(
              (task) => GoalTaskDraft(
                title: task,
                description: 'Work towards: $goalTitle',
                dueDate: milestoneStart.add(
                  Duration(
                    days: milestoneEnd.difference(milestoneStart).inDays,
                  ),
                ),
              ),
            )
            .toList(),
      );
    });
  }

  Map<String, dynamic> _stage(
    String title,
    String description,
    List<String> tasks,
  ) {
    return {
      'title': title,
      'description': description,
      'tasks': tasks,
    };
  }
}

class GoalMilestoneDraft {
  GoalMilestoneDraft({
    required this.title,
    required this.description,
    required this.targetDate,
    required this.tasks,
  });

  String title;
  String description;
  DateTime targetDate;
  List<GoalTaskDraft> tasks;
}

class GoalTaskDraft {
  GoalTaskDraft({
    required this.title,
    required this.description,
    required this.dueDate,
    this.priority = 'medium',
  });

  String title;
  String description;
  DateTime dueDate;
  String priority;
}
