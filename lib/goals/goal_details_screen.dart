
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:rysolve/goals/milestone_data.dart';
import 'package:rysolve/goals/goal_task_data.dart';
import 'package:rysolve/ai/rysolve_ai_chat_screen.dart';
import 'package:rysolve/ai/rysolve_ai_service.dart';
import 'package:rysolve/subscription/premium_service.dart';
import 'package:rysolve/subscription/paywall_screen.dart';

class GoalDetailsScreen extends StatefulWidget {
  final GoalData goal;

  const GoalDetailsScreen({
    super.key,
    required this.goal,
  });

  @override
  State<GoalDetailsScreen> createState() =>
      _GoalDetailsScreenState();
}

class _GoalDetailsScreenState extends State<GoalDetailsScreen> {
  late Future<List<MilestoneData>> _milestonesFuture;
  bool _isRevisingPlan = false;

  @override
  void initState() {
    super.initState();
    _loadMilestones();
  }

  void _loadMilestones() {
    _milestonesFuture = context
        .read<GoalsManager>()
        .getMilestones(widget.goal.id!);
  }

  Future<void> _toggleTask(GoalTaskData task) async {
    task.isCompleted = !task.isCompleted;

    await context.read<GoalsManager>().updateTask(task);

    if (mounted) {
      setState(() {});
      await _updateGoalProgress();
    }
  }


  Future<void> _revisePlanWithAi() async {
    if (!await PremiumService.instance.isPremium()) {
      if (!mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
      return;
    }
    final requestController = TextEditingController();
    final revisionRequest = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Revise this goal plan'),
        content: TextField(
          controller: requestController,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Tell Rysolve what has changed. Overdue and unfinished tasks will be considered when adjusting the remaining timeline.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, requestController.text.trim()),
            child: const Text('Create revision'),
          ),
        ],
      ),
    );
    requestController.dispose();
    if (revisionRequest == null || revisionRequest.trim().isEmpty || !mounted) return;

    setState(() => _isRevisingPlan = true);
    try {
      final manager = context.read<GoalsManager>();
      final milestones = await manager.getMilestones(widget.goal.id!);
      final existingPlan = <Map<String, dynamic>>[];
      final now = DateTime.now();
      var overdueCount = 0;
      var unfinishedCount = 0;
      for (final milestone in milestones.take(8)) {
        final tasks = await manager.getTasks(milestone.id!);
        for (final task in tasks) {
          if (!task.isCompleted) {
            unfinishedCount++;
            if (task.dueDate.isBefore(DateTime(now.year, now.month, now.day))) overdueCount++;
          }
        }
        existingPlan.add({
          'milestone': milestone.title,
          'status': milestone.status,
          'targetDate': milestone.targetDate.toIso8601String(),
          'tasks': tasks.take(8).map((task) => {
            'title': task.title,
            'dueDate': task.dueDate.toIso8601String(),
            'priority': task.priority,
            'completed': task.isCompleted,
          }).toList(),
        });
      }

      final result = await RysolveAiService().generateGoalPlan(
        goalTitle: widget.goal.title,
        description: widget.goal.description,
        targetDate: widget.goal.targetDate,
        planningNotes: '',
        revisionRequest: 'Adapt the remaining schedule using the current progress. There are $overdueCount overdue tasks and $unfinishedCount unfinished tasks. Preserve completed work, prioritise overdue tasks realistically, and redistribute remaining tasks before the existing goal deadline. User context: $revisionRequest',
        existingPlan: {'milestones': existingPlan, 'overdueTaskCount': overdueCount, 'unfinishedTaskCount': unfinishedCount, 'asOf': now.toIso8601String()},
      );
      if (!mounted) return;

      if (result.needsClarification) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('A little more information is needed'),
            content: Text(result.clarifyingQuestions.join('\n\n')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Review your revised plan'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(result.summary),
                  const SizedBox(height: 12),
                  ...result.milestones.map((milestone) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(milestone.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${milestone.tasks.length} tasks • Due ${_formatDate(milestone.targetDate)}'),
                        ...milestone.tasks.map((task) => Text('• ${task.title} (${task.priority})')),
                      ],
                    ),
                  )),
                  const SizedBox(height: 8),
                  const Text('When you confirm, unfinished tasks from the previous plan will be replaced. Completed tasks will be kept in the previous-plan section.'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep current plan'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Apply revised plan'),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        await manager.applyAiRevision(widget.goal.id!, result.milestones);
        if (!mounted) return;
        setState(_loadMilestones);
        await _updateGoalProgress();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your revised plan has been saved. Completed tasks were preserved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rysolve could not revise this plan. Please check your connection and sign-in, then try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRevisingPlan = false);
    }
  }

  Future<void> _updateGoalProgress() async {
    final manager = context.read<GoalsManager>();
    final milestones = await manager.getMilestones(widget.goal.id!);

    int totalTasks = 0;
    int completedTasks = 0;

    for (final milestone in milestones) {
      final tasks = await manager.getTasks(milestone.id!);
      totalTasks += tasks.length;
      completedTasks +=
          tasks.where((task) => task.isCompleted).length;
    }

    final progress = totalTasks == 0
        ? 0.0
        : completedTasks / totalTasks * 100;

    final updatedGoal = widget.goal;
    updatedGoal.progress = progress;

    await manager.updateGoal(updatedGoal);
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Goal Details'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Revise this plan with AI',
            onPressed: _isRevisingPlan ? null : _revisePlanWithAi,
            icon: _isRevisingPlan
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.edit_calendar_outlined),
          ),
          IconButton(
            tooltip: 'Chat with Rysolve AI about this goal',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RysolveAiChatScreen(goal: widget.goal),
                ),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<List<MilestoneData>>(
        future: _milestonesFuture,
        builder: (context, milestoneSnapshot) {
          if (milestoneSnapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (milestoneSnapshot.hasError) {
            return const Center(
              child: Text('Unable to load milestones.'),
            );
          }

          final milestones = milestoneSnapshot.data ?? [];

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.goal.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(widget.goal.description),
              const SizedBox(height: 12),
              Text(
                'Target date: ${_formatDate(widget.goal.targetDate)}',
              ),
              const SizedBox(height: 20),
              Text(
                'Overall progress',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: widget.goal.progress / 100,
                minHeight: 10,
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.goal.progress.toStringAsFixed(0)}% completed',
              ),
              const SizedBox(height: 28),
              Text(
                'Your milestones',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...milestones.map((milestone) {
                return _MilestoneCard(
                  milestone: milestone,
                  formatDate: _formatDate,
                  onTaskChanged: _toggleTask,
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  final MilestoneData milestone;
  final String Function(DateTime) formatDate;
  final Future<void> Function(GoalTaskData) onTaskChanged;

  const _MilestoneCard({
    required this.milestone,
    required this.formatDate,
    required this.onTaskChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ExpansionTile(
        initiallyExpanded: true,
        title: Text(
          milestone.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          milestone.status == 'revised'
              ? 'Previous plan • deadline ${formatDate(milestone.targetDate)}'
              : 'Deadline: ${formatDate(milestone.targetDate)}',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(milestone.description),
            ),
          ),
          FutureBuilder<List<GoalTaskData>>(
            future: context
                .read<GoalsManager>()
                .getTasks(milestone.id!),
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                );
              }

              if (snapshot.hasError) {
                return const ListTile(
                  title: Text('Unable to load tasks.'),
                );
              }

              final tasks = snapshot.data ?? [];

              return Column(
                children: tasks.map((task) {
                  return CheckboxListTile(
                    value: task.isCompleted,
                    title: Text(
                      task.title,
                      style: TextStyle(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      'Due: ${formatDate(task.dueDate)} • Priority: ${task.priority}',
                    ),
                    onChanged: (_) => onTaskChanged(task),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
