import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rysolve/subscription/premium_service.dart';

class WeeklyReportEmailTile extends StatefulWidget {
  const WeeklyReportEmailTile({super.key});
  @override
  State<WeeklyReportEmailTile> createState() => _WeeklyReportEmailTileState();
}

class _WeeklyReportEmailTileState extends State<WeeklyReportEmailTile> {
  bool? _enabled;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (FirebaseAuth.instance.currentUser == null) {
      if (mounted) setState(() => _message = 'Sign in to manage weekly email reports.');
      return;
    }
    try {
      final value = await PremiumService.instance.getWeeklyEmailEnabled();
      if (mounted) setState(() { _enabled = value; _message = null; });
    } catch (_) {
      if (mounted) {
        setState(() {
          _enabled = false;
          _message = 'Could not load your email preference. Please try again.';
        });
      }
    }
  }

  Future<void> _change(bool value) async {
    setState(() => _busy = true);
    try {
      await PremiumService.instance.setWeeklyEmailEnabled(value);
      if (mounted) setState(() { _enabled = value; _message = null; });
    } catch (e) {
      if (mounted) setState(() => _message = 'Could not update email preference. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: const Text('Weekly AI coaching emails'),
    subtitle: Text(_message ?? 'Receive your weekly report by email every Sunday.'),
    trailing: _busy || _enabled == null
      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
      : Switch(value: _enabled!, onChanged: _change),
  );
}
