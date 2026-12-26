
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:rysolve/navigation/routes.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:rysolve/goals/goal_data.dart';

class StatisticsScreen extends StatelessWidget {
  static MaterialPage page() {
    return MaterialPage(
      name: Routes.statisticsPath,
      key: ValueKey(Routes.statisticsPath),
      child: const StatisticsScreen(),
    );
  }

  const StatisticsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsManager>().goals;

    final totalGoals = goals.length;
    final completedGoals =
        goals.where((goal) => goal.status == 'completed').length;
    final activeGoals =
        goals.where((goal) => goal.status == 'active').length;

    final averageProgress = totalGoals == 0
        ? 0.0
        : goals.fold<double>(
              0,
              (total, goal) => total + goal.progress,
            ) /
            totalGoals;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
      ),
      body: goals.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No goals yet.\nCreate your first goal to see your statistics here.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => context.read<GoalsManager>().loadGoals(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Your Progress',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _statCard('Total Goals', totalGoals.toString()),
                  _statCard('Active Goals', activeGoals.toString()),
                  _statCard('Completed Goals', completedGoals.toString()),
                  _statCard(
                    'Average Progress',
                    '${averageProgress.toStringAsFixed(1)}%',
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Your Goals',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...goals.map((goal) => _goalCard(goal)),
                ],
              ),
            ),
    );
  }

  Widget _statCard(String title, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _goalCard(GoalData goal) {
    final progress = (goal.progress / 100).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              goal.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress),
            const SizedBox(height: 8),
            Text('${goal.progress.toStringAsFixed(1)}% complete'),
            const SizedBox(height: 4),
            Text('Status: ${goal.status}'),
          ],
        ),
      ),
    );
  }
}
