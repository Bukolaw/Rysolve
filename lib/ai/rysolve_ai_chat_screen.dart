import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rysolve/ai/rysolve_ai_service.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:rysolve/goals/goals_manager.dart';
import 'package:rysolve/subscription/premium_service.dart';
import 'package:rysolve/subscription/paywall_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RysolveAiChatScreen extends StatefulWidget {
  const RysolveAiChatScreen({
    super.key,
    this.goal,
  });

  final GoalData? goal;

  bool get isOverallCoach => goal == null;

  @override
  State<RysolveAiChatScreen> createState() => _RysolveAiChatScreenState();
}

class _RysolveAiChatScreenState extends State<RysolveAiChatScreen> {
  final _service = RysolveAiService();
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<RysolveAiMessage> _messages = [];
  bool _isLoadingHistory = true;
  bool _isSending = false;
  String? _error;

  String get _conversationId => widget.goal == null
      ? 'overall'
      : 'goal_${widget.goal!.id}';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      if (FirebaseAuth.instance.currentUser == null) {
        throw StateError('Sign in to use Rysolve AI.');
      }
      if (!await PremiumService.instance.isPremium()) {
        if (!mounted) return;
        final purchased = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const PaywallScreen()),
        );
        if (purchased != true) {
          setState(() { _error = 'Rysolve AI is a Premium feature. Subscribe to unlock your AI coach.'; _isLoadingHistory = false; });
          return;
        }
      }
      final messages = await _service.loadConversation(_conversationId);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(messages);
        _error = null;
        _isLoadingHistory = false;
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _friendlyError(error);
        _isLoadingHistory = false;
      });
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString();
    if (message.contains('Sign in to use Rysolve AI') ||
        message.contains('unauthenticated')) {
      return 'Sign in to use Rysolve AI. Your goals and offline planning remain available in guest mode.';
    }
    if (message.contains('permission-denied')) {
      return 'Rysolve AI is a Premium feature. Subscribe to unlock your AI coach.';
    }
    return 'Rysolve AI is temporarily unavailable. Please try again in a moment.';
  }

  Future<Map<String, dynamic>> _buildGoalContext() async {
    final manager = context.read<GoalsManager>();
    if (widget.goal != null) {
      final goal = widget.goal!;
      final milestones = await manager.getMilestones(goal.id!);
      final milestoneContext = <Map<String, dynamic>>[];
      for (final milestone in milestones) {
        final tasks = await manager.getTasks(milestone.id!);
        milestoneContext.add({
          'title': milestone.title,
          'description': milestone.description,
          'targetDate': milestone.targetDate.toIso8601String(),
          'status': milestone.status,
          'tasks': tasks.map((task) => {
            'title': task.title,
            'description': task.description,
            'dueDate': task.dueDate.toIso8601String(),
            'priority': task.priority,
            'isCompleted': task.isCompleted,
          }).toList(),
        });
      }
      return {
        'type': 'single_goal',
        'goal': {
          'title': goal.title,
          'description': goal.description,
          'targetDate': goal.targetDate.toIso8601String(),
          'status': goal.status,
          'progressPercent': goal.progress,
          'milestones': milestoneContext,
        },
      };
    }

    final summaries = <Map<String, dynamic>>[];
    for (final goal in manager.goals.take(6)) {
      final milestones = await manager.getMilestones(goal.id!);
      final milestoneSummaries = <Map<String, dynamic>>[];
      for (final milestone in milestones.take(4)) {
        final tasks = await manager.getTasks(milestone.id!);
        milestoneSummaries.add({
          'title': milestone.title,
          'targetDate': milestone.targetDate.toIso8601String(),
          'tasks': tasks.take(5).map((task) => {
            'title': task.title,
            'dueDate': task.dueDate.toIso8601String(),
            'isCompleted': task.isCompleted,
          }).toList(),
        });
      }
      summaries.add({
        'title': goal.title,
        'description': goal.description,
        'targetDate': goal.targetDate.toIso8601String(),
        'status': goal.status,
        'progressPercent': goal.progress,
        'milestones': milestoneSummaries,
      });
    }
    return {'type': 'all_goals', 'goals': summaries};
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
      _error = null;
      _messages.add(RysolveAiMessage(role: 'user', content: text));
      _messageController.clear();
    });
    _scrollToBottom();

    try {
      final goalContext = await _buildGoalContext();
      final reply = await _service.sendMessage(
        conversationId: _conversationId,
        scope: widget.isOverallCoach ? 'overall' : 'goal',
        message: text,
        context: goalContext,
      );
      if (!mounted) return;
      setState(() {
        _messages.add(RysolveAiMessage(role: 'assistant', content: reply));
      });
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isOverallCoach ? 'Rysolve AI Coach' : 'Goal AI Coach';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (widget.goal != null)
              Text(
                widget.goal!.title,
                style: Theme.of(context).textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (widget.isOverallCoach)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                'Your coach can review your goals together, help you prioritise and identify competing deadlines.',
                textAlign: TextAlign.center,
              ),
            ),
          if (_error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_error!),
            ),
          Expanded(
            child: _isLoadingHistory
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            widget.isOverallCoach
                                ? 'Ask me to review your goals, plan your week or help you decide what to focus on next.'
                                : 'Tell me what is challenging you, ask for advice or discuss how to adapt this goal plan.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length + (_isSending ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index >= _messages.length) {
                            return const Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          final message = _messages[index];
                          final isAssistant = message.role == 'assistant';
                          return Align(
                            alignment: isAssistant
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: Container(
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.82,
                              ),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              decoration: BoxDecoration(
                                color: isAssistant
                                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                                    : Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: SelectableText(message.content),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Ask Rysolve AI...',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending || _isLoadingHistory ? null : _sendMessage,
                    icon: const Icon(Icons.send),
                    tooltip: 'Send message',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
