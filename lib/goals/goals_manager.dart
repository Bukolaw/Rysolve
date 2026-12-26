import 'package:flutter/foundation.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:rysolve/goals/milestone_data.dart';
import 'package:rysolve/goals/goal_task_data.dart';
import 'package:rysolve/model/habit_model.dart';
import 'package:rysolve/goals/goal_breakdown_engine.dart';
import 'package:rysolve/subscription/weekly_report_service.dart';

class GoalsManager extends ChangeNotifier {
  final rysolveModel _database;

  GoalsManager(this._database);

  List<GoalData> _goals = [];

  List<GoalData> get goals => List.unmodifiable(_goals);

  Future<void> _syncWeeklyReportContext() async {
    try {
      final goalSummaries = <Map<String, dynamic>>[];
      for (final goal in _goals) {
        if (goal.id == null) continue;
        final milestones = await _database.getMilestones(goal.id!);
        final milestoneSummaries = <Map<String, dynamic>>[];
        for (final milestone in milestones) {
          if (milestone.id == null) continue;
          final tasks = await _database.getGoalTasks(milestone.id!);
          milestoneSummaries.add({
            'title': milestone.title,
            'targetDate': milestone.targetDate.toIso8601String(),
            'tasks': tasks.map((task) => {
              'title': task.title,
              'dueDate': task.dueDate.toIso8601String(),
              'completed': task.isCompleted,
              'priority': task.priority,
            }).toList(),
          });
        }
        goalSummaries.add({
          'title': goal.title,
          'description': goal.description,
          'targetDate': goal.targetDate.toIso8601String(),
          'progress': goal.progress,
          'milestones': milestoneSummaries,
        });
      }
      await WeeklyReportService.instance.syncContext({'goals': goalSummaries});
    } catch (_) {
      // Reports must never interrupt local goal tracking when offline.
    }
  }

  Future<void> loadGoals() async {
    _goals = await _database.getGoals();
    notifyListeners();
    await _syncWeeklyReportContext();
  }


Future<void> createGoal(
  GoalData goal,
  List<GoalMilestoneDraft> milestones,
) async {
  final id = await _database.insertGoal(goal);
  goal.id = id;

  for (var i = 0; i < milestones.length; i++) {
    final draft = milestones[i];

    final milestoneId = await _database.insertMilestone(
      MilestoneData(
        goalId: id,
        title: draft.title,
        description: draft.description,
        position: i,
        targetDate: draft.targetDate,
      ),
    );

    for (final task in draft.tasks) {
      await _database.insertGoalTask(
        GoalTaskData(
          goalId: id,
          milestoneId: milestoneId,
          title: task.title,
          description: task.description,
          dueDate: task.dueDate,
          priority: task.priority,
        ),
      );
    }
  }

  _goals.insert(0, goal);
  notifyListeners();
  await _syncWeeklyReportContext();
}

  Future<void> updateGoal(GoalData goal) async {
    await _database.updateGoal(goal);
    final index = _goals.indexWhere((item) => item.id == goal.id);

    if (index != -1) {
      _goals[index] = goal;
      notifyListeners();
      await _syncWeeklyReportContext();
    }
  }

  Future<void> deleteGoal(int id) async {
    await _database.deleteGoal(id);
    _goals.removeWhere((goal) => goal.id == id);
    notifyListeners();
    await _syncWeeklyReportContext();
  }

Future<void> addMilestone(MilestoneData milestone) async {
  await _database.insertMilestone(milestone);
  notifyListeners();
  await _syncWeeklyReportContext();
}

  Future<List<MilestoneData>> getMilestones(int goalId) {
    return _database.getMilestones(goalId);
  }

Future<void> addTask(GoalTaskData task) async {
  await _database.insertGoalTask(task);
  notifyListeners();
  await _syncWeeklyReportContext();
}

  Future<List<GoalTaskData>> getTasks(int milestoneId) {
    return _database.getGoalTasks(milestoneId);
  }

  Future<void> updateTask(GoalTaskData task) async {
    if (task.id == null) {
      await _database.updateGoalTask(task);
      await _syncWeeklyReportContext();
      return;
    }

    final milestones = await _database.getMilestones(task.goalId);

    GoalTaskData? previousTask;
    MilestoneData? currentMilestone;

    for (final milestone in milestones) {
      if (milestone.id == null) continue;

      final tasks = await _database.getGoalTasks(milestone.id!);
      for (final existingTask in tasks) {
        if (existingTask.id == task.id) {
          previousTask = existingTask;
          currentMilestone = milestone;
          break;
        }
      }

      if (previousTask != null) break;
    }

    await _database.updateGoalTask(task);

    final newlyCompleted = previousTask != null &&
        !previousTask.isCompleted &&
        task.isCompleted;

    final completedTask = previousTask;
    final milestoneToAdjust = currentMilestone;

    if (newlyCompleted &&
        completedTask != null &&
        milestoneToAdjust != null) {
      final today = DateTime.now();
      final dueDate = DateTime(
        completedTask.dueDate.year,
        completedTask.dueDate.month,
        completedTask.dueDate.day,
      );
      final todayDate = DateTime(today.year, today.month, today.day);

      final delayDays = todayDate.difference(dueDate).inDays;

      if (delayDays > 0) {
        for (final milestone in milestones) {
          if (milestone.id == null) continue;

          final isLaterMilestone =
              milestone.position > milestoneToAdjust.position;
          final isCurrentMilestone =
              milestone.id == milestoneToAdjust.id;

          if (!isCurrentMilestone && !isLaterMilestone) continue;

          final tasks = await _database.getGoalTasks(milestone.id!);

          for (final remainingTask in tasks) {
            if (remainingTask.id == task.id ||
                remainingTask.isCompleted) {
              continue;
            }

            if (remainingTask.dueDate.isAfter(completedTask.dueDate)) {
              remainingTask.dueDate =
                  remainingTask.dueDate.add(Duration(days: delayDays));
              await _database.updateGoalTask(remainingTask);
            }
          }

          if (milestone.status != 'completed' &&
              milestone.status != 'revised' &&
              milestone.targetDate.isAfter(completedTask.dueDate)) {
            milestone.targetDate =
                milestone.targetDate.add(Duration(days: delayDays));
            await _database.updateMilestone(milestone);
          }
        }
      }
    }

    final goal = _goals.firstWhere(
      (item) => item.id == task.goalId,
      orElse: () => throw StateError('Goal not found.'),
    );

    var totalTasks = 0;
    var completedTasks = 0;

    for (final milestone in milestones) {
      if (milestone.id == null) continue;

      final tasks = await _database.getGoalTasks(milestone.id!);
      totalTasks += tasks.length;
      completedTasks += tasks.where((item) => item.isCompleted).length;
    }

    if (totalTasks > 0) {
      goal.progress = (completedTasks / totalTasks) * 100;
      await _database.updateGoal(goal);

      final index = _goals.indexWhere((item) => item.id == goal.id);
      if (index != -1) {
        _goals[index] = goal;
      }
    }

    notifyListeners();
    await _syncWeeklyReportContext();
  }

 Future<void> deleteTask(int id) async {
   await _database.deleteGoalTask(id);
   notifyListeners();
   await _syncWeeklyReportContext();
 }
  /// Applies a user-confirmed AI revision. Completed tasks are retained under
  /// milestones marked as revised; only incomplete tasks are removed.
  Future<void> applyAiRevision(
    int goalId,
    List<GoalMilestoneDraft> revisedMilestones,
  ) async {
    final previousMilestones = await _database.getMilestones(goalId);

    for (final milestone in previousMilestones) {
      final existingTasks = await _database.getGoalTasks(milestone.id!);
      for (final task in existingTasks) {
        if (!task.isCompleted && task.id != null) {
          await _database.deleteGoalTask(task.id!);
        }
      }
      milestone.status = 'revised';
      await _database.updateMilestone(milestone);
    }

    for (var i = 0; i < revisedMilestones.length; i++) {
      final draft = revisedMilestones[i];
      final milestoneId = await _database.insertMilestone(
        MilestoneData(
          goalId: goalId,
          title: draft.title,
          description: draft.description,
          position: previousMilestones.length + i,
          targetDate: draft.targetDate,
          status: 'pending',
        ),
      );
      for (final task in draft.tasks) {
        await _database.insertGoalTask(
          GoalTaskData(
            goalId: goalId,
            milestoneId: milestoneId,
            title: task.title,
            description: task.description,
            dueDate: task.dueDate,
            priority: task.priority,
          ),
        );
      }
    }
    await loadGoals();
  }

}
