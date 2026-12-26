import 'package:flutter/material.dart';
import 'package:rysolve/subscription/weekly_report_service.dart';

class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});
  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  late Future<Map<String, dynamic>?> _report;
  @override
  void initState() {
    super.initState();
    _report = WeeklyReportService.instance.latestReport();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Weekly coaching report')),
    body: FutureBuilder<Map<String, dynamic>?>(
      future: _report,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Your report could not be loaded. Please try again later.'),
          ));
        }
        final report = snapshot.data;
        if (report == null) {
          return const Center(child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Your first weekly report will appear here after enough goal activity has been recorded.'),
          ));
        }
        return ListView(padding: const EdgeInsets.all(20), children: [
          Text('Week ending ${report['weekEnding'] ?? ''}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          SelectableText((report['content'] ?? '').toString(), style: Theme.of(context).textTheme.bodyLarge),
        ]);
      },
    ),
  );
}
