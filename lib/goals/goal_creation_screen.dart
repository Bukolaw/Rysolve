
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:rysolve/goals/goal_breakdown_engine.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:rysolve/ai/rysolve_ai_service.dart';
import 'package:rysolve/subscription/premium_service.dart';
import 'package:rysolve/subscription/paywall_screen.dart';

class GoalCreationScreen extends StatefulWidget {
  const GoalCreationScreen({super.key});

  @override
  State<GoalCreationScreen> createState() =>
      _GoalCreationScreenState();
}

class _GoalCreationScreenState extends State<GoalCreationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _planningNotesController = TextEditingController();
  final _aiService = RysolveAiService();

  DateTime? _targetDate;
  List<GoalMilestoneDraft>? _generatedPlan;
  bool _isSaving = false;
  bool _isGeneratingPlan = false;
  String? _planSummary;
  List<String> _clarifyingQuestions = [];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _planningNotesController.dispose();
    super.dispose();
  }

  Future<void> _selectTargetDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(
        const Duration(days: 30),
      ),
      firstDate: DateTime.now().add(
        const Duration(days: 1),
      ),
      lastDate: DateTime.now().add(
        const Duration(days: 3650),
      ),
    );

    if (selectedDate != null) {
      setState(() {
        _targetDate = selectedDate;
        _generatedPlan = null;
      });
    }
  }

  Future<void> _generatePlan() async {
    if (!_formKey.currentState!.validate()) return;
    final premium = await PremiumService.instance.isPremium();
    if (!premium) {
      if (!mounted) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
      return;
    }

    if (_targetDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a target date.')),
      );
      return;
    }

    setState(() {
      _isGeneratingPlan = true;
      _generatedPlan = null;
      _clarifyingQuestions = [];
      _planSummary = null;
    });

    try {
      final result = await _aiService.generateGoalPlan(
        goalTitle: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        targetDate: _targetDate!,
        planningNotes: _planningNotesController.text.trim(),
      );

      if (!mounted) return;
      if (result.needsClarification) {
        setState(() {
          _clarifyingQuestions = result.clarifyingQuestions;
          _planSummary = result.summary;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rysolve needs a little more information. Answer the questions below and try again.'),
          ),
        );
        return;
      }

      setState(() {
        _generatedPlan = result.milestones;
        _planSummary = result.summary;
      });
    } catch (error) {
      if (!mounted) return;
      // Preserve goal creation for guest users and during temporary AI outages.
      try {
        final plan = GoalBreakdownEngine().generate(
          goalTitle: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          startDate: DateTime.now(),
          targetDate: _targetDate!,
        );
        setState(() {
          _generatedPlan = plan;
          _planSummary = 'An offline starter plan is shown because Rysolve AI is unavailable. You can edit every milestone and task before saving.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('AI planning is unavailable. An editable offline starter plan has been created.'),
          ),
        );
      } catch (fallbackError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not generate a plan: $fallbackError')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPlan = false);
    }
  }

  Future<void> _saveGoal() async {
    if (_generatedPlan == null || _targetDate == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final goal = GoalData(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        createdAt: DateTime.now(),
        targetDate: _targetDate!,
      );

     await context.read<GoalsManager>().createGoal(
       goal,
       _generatedPlan!,
     );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your goal has been created!'),
        ),
      );

      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save goal: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create a Goal'),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'What do you want to achieve?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Start with your ambition. Rysolve will help '
              'you turn it into manageable steps.',
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Goal title',
                hintText: 'e.g. Launch my business',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a goal title.';
                }
                return null;
              },
              onChanged: (_) {
                setState(() {
                  _generatedPlan = null;
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Describe your goal',
                hintText:
                    'What do you want to achieve and why?',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                setState(() {
                  _generatedPlan = null;
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _planningNotesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Your availability and constraints (optional)',
                hintText: 'For example: I can spend 5 hours a week, I am a beginner, and my budget is limited.',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                setState(() {
                  _generatedPlan = null;
                });
              },
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _selectTargetDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _targetDate == null
                    ? 'Choose target date'
                    : 'Target: ${_targetDate!.day}/'
                        '${_targetDate!.month}/'
                        '${_targetDate!.year}',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isGeneratingPlan ? null : _generatePlan,
              icon: _isGeneratingPlan
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_isGeneratingPlan ? 'Building your plan...' : 'Create personalised AI plan'),
            ),
            if (_clarifyingQuestions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('A few questions to personalise your plan', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._clarifyingQuestions.map((question) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• $question'),
                      )),
                      const SizedBox(height: 8),
                      const Text('Add your answers in the availability and constraints field above, then generate the plan again.'),
                    ],
                  ),
                ),
              ),
            ],
            if (_generatedPlan != null) ...[
              if (_planSummary != null && _planSummary!.isNotEmpty) ...[
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(_planSummary!),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              const Text(
                'Your proposed plan',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Review the milestones and tasks before saving.',
              ),
              const SizedBox(height: 16),

..._generatedPlan!.asMap().entries.map((entry) {
  final index = entry.key;
  final milestone = entry.value;

  return Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            initialValue: milestone.title,
            decoration: const InputDecoration(
              labelText: 'Milestone title',
            ),
            onChanged: (value) {
              milestone.title = value;
            },
          ),
          TextFormField(
            initialValue: milestone.description,
            decoration: const InputDecoration(
              labelText: 'Milestone description',
            ),
            onChanged: (value) {
              milestone.description = value;
            },
          ),

const SizedBox(height: 12),
OutlinedButton.icon(
  onPressed: () async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: milestone.targetDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (selectedDate != null) {
      setState(() {
        milestone.targetDate = selectedDate;
      });
    }
  },
  icon: const Icon(Icons.calendar_today),
  label: Text(
    'Milestone deadline: '
    '${milestone.targetDate.day}/'
    '${milestone.targetDate.month}/'
    '${milestone.targetDate.year}',
  ),
),

          const SizedBox(height: 12),
          Text(
            'Tasks',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          ...milestone.tasks.asMap().entries.map((taskEntry) {
            final taskIndex = taskEntry.key;
            final task = taskEntry.value;


return ListTile(
  contentPadding: EdgeInsets.zero,
  title: TextFormField(
    initialValue: task.title,
    decoration: const InputDecoration(
      labelText: 'Task name',
    ),
    onChanged: (value) {
      task.title = value;
    },
  ),
  subtitle: TextButton.icon(
    onPressed: () async {
      final selectedDate = await showDatePicker(
        context: context,
        initialDate: task.dueDate,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );

      if (selectedDate != null) {
        setState(() {
          task.dueDate = selectedDate;
        });
      }
    },
    icon: const Icon(Icons.calendar_today, size: 16),
    label: Text(
      'Due: ${task.dueDate.day}/'
      '${task.dueDate.month}/'
      '${task.dueDate.year}',
    ),
  ),
  trailing: IconButton(
    icon: const Icon(Icons.delete_outline),
    onPressed: () {
      setState(() {
        milestone.tasks.removeAt(taskIndex);
      });
    },
  ),
);
}),
          TextButton.icon(
            onPressed: () {
              setState(() {
                milestone.tasks.add(
                  GoalTaskDraft(
                    title: '',
                    description: '',
                    dueDate: milestone.targetDate,
                  ),
                );
              });
            },
            icon: const Icon(Icons.add),
            label: const Text('Add task'),
          ),
        ],
      ),
    ),
  );
}),

              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveGoal,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  _isSaving ? 'Saving...' : 'Confirm and save goal',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
