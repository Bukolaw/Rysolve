import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:rysolve/subscription/premium_service.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});
  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  static const bool _showPreview = bool.fromEnvironment('PAYWALL_PREVIEW');
  static final Uri _termsUri = Uri.parse('https://github.com/Bukolaw/Rysolve/blob/main/terms-of-service.html');
  static final Uri _privacyUri = Uri.parse('https://github.com/Bukolaw/Rysolve/blob/main/privacy-policy.html');

  Future<void> _openLegal(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open this page. Please try again later.')));
    }
  }

  Offerings? _offerings;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      debugPrint('REVENUECAT: Initialising...');
      await PremiumService.instance.initialize();

      debugPrint(
        'REVENUECAT: Configured = ${PremiumService.instance.isConfigured}',
      );

      final offerings = await PremiumService.instance.getOfferings();

      debugPrint('REVENUECAT: Current offering = ${offerings.current?.identifier}');
      debugPrint(
        'REVENUECAT: Available packages = ${offerings.current?.availablePackages.length ?? 0}',
      );

      if (mounted) {
        setState(() => _offerings = offerings);
      }
    } catch (e, stackTrace) {
      debugPrint('REVENUECAT ERROR: $e');
      debugPrint('$stackTrace');

      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _buy(Package package) async {
    setState(() => _busy = true);
    try {
      final active = await PremiumService.instance.purchase(package);
      if (!mounted) return;
      if (active) Navigator.of(context).pop(true);
      else setState(() => _error = 'Purchase completed, but Premium is not active yet. Please restore purchases or try again.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final active = await PremiumService.instance.restore();
      if (!mounted) return;
      if (active) Navigator.of(context).pop(true);
      else setState(() => _error = 'No active Rysolve Premium subscription was found. If you previously subscribed, check that you are using the same Apple or Google account and try again.');
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _previewPlan(String name, String price, String billing, {bool featured = false}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(
          color: featured ? colors.primary : colors.outline,
          width: featured ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.radio_button_unchecked),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(billing),
                if (featured)
                  Text('BEST VALUE', style: TextStyle(color: colors.primary, fontSize: 11)),
              ],
            ),
          ),
          Text(price, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final packages = _offerings?.current?.availablePackages ?? const <Package>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Rysolve Premium')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.auto_awesome, size: 56),
        const SizedBox(height: 16),
        const Text('Make your goals work smarter', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        const Text('Unlock AI goal creation, personalised coaching, adaptive plans, progress insights and weekly coaching reports.', textAlign: TextAlign.center),
        const SizedBox(height: 24),
        if (_loading) const Center(child: CircularProgressIndicator()),
        for (final package in packages)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton(
              onPressed: _busy ? null : () => _buy(package),
              child: Text('${package.storeProduct.title} · ${package.storeProduct.priceString}'),
            ),
          ),
        if (!_loading && packages.isEmpty && _showPreview) ...[
          _previewPlan('Monthly', '£4.99', 'Billed monthly'),
          const SizedBox(height: 12),
          _previewPlan('Annual', '£39.99', 'Billed annually', featured: true),
        ],
        if (!_loading && packages.isEmpty && !_showPreview)
          const Text('Subscription options are not available yet. Please try again later.'),
        TextButton(onPressed: _busy ? null : _restore, child: const Text('Restore purchases')),
        const SizedBox(height: 8),
        const Text('Subscriptions renew automatically unless cancelled at least 24 hours before the current period ends. Payment is charged to your Apple or Google account. Manage or cancel your subscription in your store account settings. Deleting your Rysolve account does not cancel a store subscription.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 20, children: [
          TextButton(onPressed: () => _openLegal(_termsUri), child: const Text('Terms of Service')),
          TextButton(onPressed: () => _openLegal(_privacyUri), child: const Text('Privacy Policy')),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_busy) const Center(child: CircularProgressIndicator()),
      ]),
    );
  }
}
