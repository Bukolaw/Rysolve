
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:rysolve/goals/goal_creation_screen.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:rysolve/goals/goal_details_screen.dart';
import 'package:rysolve/navigation/routes.dart';
import 'package:rysolve/ai/rysolve_ai_chat_screen.dart';
import 'package:rysolve/subscription/weekly_report_screen.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  static MaterialPage page() {
    return MaterialPage(
      name: Routes.goalsPath,
      child: const GoalsScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goalsManager = Provider.of<GoalsManager>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Goals'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'View weekly coaching report',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const WeeklyReportScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Open your overall AI Coach',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RysolveAiChatScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: goalsManager.goals.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.flag_outlined,
                      size: 64,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Your goals start here',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Create a goal and Rysolve will help '
                      'break it down into manageable milestones.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: goalsManager.goals.length,
              itemBuilder: (context, index) {
                final goal = goalsManager.goals[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: Text(goal.title),
                    subtitle: Text(
                      'Target: ${goal.targetDate.day}/'
                      '${goal.targetDate.month}/'
                      '${goal.targetDate.year}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => GoalDetailsScreen(
                            goal: goal,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const GoalCreationScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Create goal'),
      ),
    );
  }
}
