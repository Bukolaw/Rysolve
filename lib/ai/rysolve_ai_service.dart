import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rysolve/goals/goal_breakdown_engine.dart';

class RysolveAiMessage {
  const RysolveAiMessage({
    required this.role,
    required this.content,
    this.createdAt,
  });

  final String role;
  final String content;
  final DateTime? createdAt;

  factory RysolveAiMessage.fromMap(Map<dynamic, dynamic> map) {
    final rawDate = map['createdAt'];
    return RysolveAiMessage(
      role: map['role'] == 'assistant' ? 'assistant' : 'user',
      content: (map['content'] ?? '').toString(),
      createdAt: rawDate is String ? DateTime.tryParse(rawDate) : null,
    );
  }
}

class RysolveAiPlanResult {
  const RysolveAiPlanResult({
    required this.needsClarification,
    required this.clarifyingQuestions,
    required this.summary,
    required this.milestones,
  });

  final bool needsClarification;
  final List<String> clarifyingQuestions;
  final String summary;
  final List<GoalMilestoneDraft> milestones;
}

class RysolveAiService {
  RysolveAiService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'europe-west2');

  final FirebaseFunctions _functions;

  void _requireSignedIn() {
    if (FirebaseAuth.instance.currentUser == null) {
      throw StateError('Sign in to use Rysolve AI. Your goals remain available in guest mode.');
    }
  }

  Future<List<RysolveAiMessage>> loadConversation(String conversationId) async {
    _requireSignedIn();
    final callable = _functions.httpsCallable('getRysolveAiConversation');
    final result = await callable.call(<String, dynamic>{
      'conversationId': conversationId,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final messages = (data['messages'] as List? ?? const [])
        .whereType<Map>()
        .map(RysolveAiMessage.fromMap)
        .toList();
    return messages;
  }

  Future<String> sendMessage({
    required String conversationId,
    required String scope,
    required String message,
    required Map<String, dynamic> context,
  }) async {
    _requireSignedIn();
    final callable = _functions.httpsCallable(
      'sendRysolveAiMessage',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 70)),
    );
    final result = await callable.call(<String, dynamic>{
      'conversationId': conversationId,
      'scope': scope,
      'message': message,
      'context': context,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return (data['reply'] ?? '').toString();
  }

  Future<RysolveAiPlanResult> generateGoalPlan({
    required String goalTitle,
    required String description,
    required DateTime targetDate,
    required String planningNotes,
    String? revisionRequest,
    Map<String, dynamic>? existingPlan,
  }) async {
    _requireSignedIn();
    final callable = _functions.httpsCallable(
      'generateRysolveGoalPlan',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 70)),
    );
    final result = await callable.call(<String, dynamic>{
      'goalTitle': goalTitle,
      'description': description,
      'targetDate': targetDate.toIso8601String(),
      'planningNotes': planningNotes,
      if (revisionRequest != null) 'revisionRequest': revisionRequest,
      if (existingPlan != null) 'existingPlan': existingPlan,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final needsClarification = data['needsClarification'] == true;
    final questions = (data['clarifyingQuestions'] as List? ?? const [])
        .map((item) => item.toString())
        .take(4)
        .toList();

    final now = DateTime.now();
    final maxDays = targetDate.difference(now).inDays.clamp(1, 3650).toInt();
    final milestones = <GoalMilestoneDraft>[];
    if (!needsClarification) {
      for (final rawMilestone in (data['milestones'] as List? ?? const [])) {
        if (rawMilestone is! Map) continue;
        final milestone = Map<String, dynamic>.from(rawMilestone);
        final milestoneDay = (milestone['daysFromStart'] as num?)
                ?.toInt()
                .clamp(1, maxDays)
                .toInt() ??
            maxDays;
        final milestoneDate = now.add(Duration(days: milestoneDay));
        final tasks = <GoalTaskDraft>[];
        for (final rawTask in (milestone['tasks'] as List? ?? const [])) {
          if (rawTask is! Map) continue;
          final task = Map<String, dynamic>.from(rawTask);
          final dueDay = (task['daysFromStart'] as num?)
                  ?.toInt()
                  .clamp(1, milestoneDay)
                  .toInt() ??
              milestoneDay;
          final taskTitle = (task['title'] ?? '').toString().trim();
          if (taskTitle.isEmpty) continue;
          tasks.add(GoalTaskDraft(
            title: taskTitle,
            description: (task['description'] ?? '').toString(),
            dueDate: now.add(Duration(days: dueDay)),
            priority: (task['priority'] ?? 'medium').toString(),
          ));
        }
        final milestoneTitle = (milestone['title'] ?? '').toString().trim();
        if (milestoneTitle.isEmpty || tasks.isEmpty) continue;
        milestones.add(GoalMilestoneDraft(
          title: milestoneTitle,
          description: (milestone['description'] ?? '').toString(),
          targetDate: milestoneDate,
          tasks: tasks,
        ));
      }
      if (milestones.isEmpty) {
        throw StateError('Rysolve AI returned an empty plan. Please try again.');
      }
    }

    return RysolveAiPlanResult(
      needsClarification: needsClarification,
      clarifyingQuestions: questions,
      summary: (data['summary'] ?? '').toString(),
      milestones: milestones,
    );
  }
}
