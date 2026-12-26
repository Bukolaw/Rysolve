import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../subscription/premium_service.dart';

class WeeklyReportService {
  WeeklyReportService._();
  static final WeeklyReportService instance = WeeklyReportService._();

  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'europe-west2');

  Future<void> syncContext(Map<String, dynamic> context) async {
    if (FirebaseAuth.instance.currentUser == null) return;
    await _functions.httpsCallable('syncWeeklyReportContext').call(context);
  }

  Future<Map<String, dynamic>?> latestReport() async {
    if (FirebaseAuth.instance.currentUser == null) return null;
    if (!await PremiumService.instance.isPremium()) return null;
    final result = await _functions.httpsCallable('getLatestWeeklyReport').call();
    final data = Map<String, dynamic>.from(result.data as Map);
    final report = data['report'];
    return report is Map ? Map<String, dynamic>.from(report) : null;
  }
}
