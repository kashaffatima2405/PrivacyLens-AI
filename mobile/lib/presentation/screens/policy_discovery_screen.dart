import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/discovery_result.dart';
import '../../data/models/installed_app.dart';
import '../../data/models/permission_result.dart';
import '../../data/services/policy_discovery_service.dart';
import '../../presentation/widgets/discovery_consent_dialog.dart';

/// The privacy investigation workflow (Phase 3, Part D).
///
/// Steps shown, in order:
///   1. Checking application permissions (already done — the
///      result from the permission screen is passed in and shown)
///   2. Finding official application information
///   3. Finding Privacy Policy
///   4. Finding Terms and Conditions
///   5. Checking Data Safety disclosures
///   6. Preparing privacy investigation report
///
/// Honest progress: while the backend is working, the screen shows
/// ONE indeterminate "Contacting the backend…" state — it does NOT
/// animate steps one by one as if they were finishing. Each step's
/// real status (Confirmed / Not confirmed / Not found / Partly
/// read) is shown only after the backend replies. The report step
/// is the summary the backend actually returned.
///
/// Manual fallback: when automatic discovery fails, the user can
/// paste a link or text and run the check again. Manual results
/// are always shown as "Not confirmed".
class PolicyDiscoveryScreen extends StatefulWidget {
  PolicyDiscoveryScreen({
    super.key,
    required this.app,
    required this.permissions,
    PolicyDiscoveryService? discoveryService,
  }) : _discoveryService = discoveryService ?? PolicyDiscoveryService();

  final InstalledApp app;
  final PermissionResult permissions;
  final PolicyDiscoveryService _discoveryService;

  @override
  State<PolicyDiscoveryScreen> createState() => _PolicyDiscoveryScreenState();
}

class _PolicyDiscoveryScreenState extends State<PolicyDiscoveryScreen> {
  DiscoveryResult? _result;
  String? _error;
  String _backendUrl = '';
  bool _running = false;
  bool _consented = false;
  final TextEditingController _manualUrlController = TextEditingController();
  final TextEditingController _pastedTextController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _manualUrlController.dispose();
    _pastedTextController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final backendUrl = await widget._discoveryService.backendUrl();
    if (!mounted) return;
    setState(() => _backendUrl = backendUrl);
    final consented = await showDiscoveryConsentDialog(
      context,
      widget.app,
      backendUrl,
    );
    if (!mounted) return;
    if (!consented) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _consented = true);
    await _runDiscovery();
  }

  Future<void> _runDiscovery({String? manualUrl, String? pastedText}) async {
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final result = await widget._discoveryService.discover(
        packageName: widget.app.packageName,
        appName: widget.app.appName,
        manualUrl: manualUrl,
        pastedText: pastedText,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _running = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Checking ${widget.app.appName}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _stepTile(
            context,
            number: 1,
            title: 'Checking application permissions',
            status: DiscoveryStatus.verified,
            detail:
                '${widget.permissions.totalCount} total permissions · '
                '${widget.permissions.grantedCount} granted · '
                '${widget.permissions.deniedCount} not granted · '
                '${widget.permissions.dangerousCount} sensitive.',
          ),
          const SizedBox(height: 8),
          if (_running) ...<Widget>[
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Contacting the backend… This reads the official Play Store '
              'listing and the documents it links to. It can take up to '
              'about 30 seconds. Nothing here is shown until the backend '
              'actually replies.',
              style: theme.textTheme.bodyMedium,
            ),
          ] else if (_error != null) ...<Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'The check could not run',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => _runDiscovery(),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (_result != null) ...<Widget>[
            ..._result!.steps.map(
              (step) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _stepTile(
                  context,
                  number: _result!.steps.indexOf(step) + 2,
                  title: step.title,
                  status: step.status,
                  detail: step.detail,
                  sourceUrl: step.sourceUrl,
                  excerpt: step.excerpt,
                ),
              ),
            ),
            _stepTile(
              context,
              number: 6,
              title: 'Preparing privacy investigation report',
              status:
                  _result!.steps.any(
                        (s) => s.status == DiscoveryStatus.verified,
                      )
                      ? DiscoveryStatus.verified
                      : DiscoveryStatus.unavailable,
              detail: _result!.summary,
            ),
            const SizedBox(height: 16),
            _documentCard(context, 'Privacy Policy', _result!.privacyPolicy),
            const SizedBox(height: 12),
            _documentCard(context, 'Terms and Conditions', _result!.terms),
            const SizedBox(height: 12),
            _documentCard(context, 'Data Safety', _result!.dataSafety),
            const SizedBox(height: 16),
            _manualFallbackCard(context),
          ],
          if (_consented && _backendUrl.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              'Checked via: $_backendUrl',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              'Only this app\'s name and package name were sent. '
              'Your installed-app list was not sent.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _manualFallbackCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Could not find a document? Try it yourself',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Paste the official Privacy Policy or Terms link, or paste '
              'the document text. Results from a link or text you give '
              'are always shown as "Not confirmed".',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manualUrlController,
              decoration: const InputDecoration(
                labelText: 'Official document link (https)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                final url = _manualUrlController.text.trim();
                if (url.isNotEmpty) _runDiscovery(manualUrl: url);
              },
              child: const Text('Check this link'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pastedTextController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Or paste the document text here',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                final text = _pastedTextController.text.trim();
                if (text.isNotEmpty) _runDiscovery(pastedText: text);
              },
              child: const Text('Use this text'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _documentCard(
    BuildContext context,
    String title,
    DiscoveryDocument doc,
  ) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(label: Text(doc.status.label)),
              ],
            ),
            const SizedBox(height: 8),
            Text(doc.detail),
            if (doc.sourceName != null) ...<Widget>[
              const SizedBox(height: 8),
              Text('Source: ${doc.sourceName}'),
            ],
            if (doc.sourceUrl != null) ...<Widget>[
              const SizedBox(height: 4),
              SelectableText(
                doc.sourceUrl!,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (doc.excerpt != null && doc.excerpt!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                doc.excerpt!,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (doc.wordCount > 0) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                '${doc.wordCount} words read.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (doc.retrievedAt != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Retrieved: ${doc.retrievedAt}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (title == 'Data Safety' &&
                doc.dataSafetyCategories.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              const Text(
                'Data categories mentioned:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final category in doc.dataSafetyCategories)
                    Chip(label: Text(category)),
                ],
              ),
            ],
            if (title == 'Data Safety') ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Encryption in transit: ${_boolLabel(doc.encryptionInTransit)}',
              ),
              Text(
                'Data deletion requests: ${_boolLabel(doc.deletionSupported)}',
              ),
              Text('Tracking mentioned: ${_boolLabel(doc.tracking)}'),
              const SizedBox(height: 4),
              const Text(
                'Data Safety is developer-declared, not an independent '
                'security audit.',
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _boolLabel(bool? value) {
    if (value == null) return 'Not stated in what could be read';
    return value ? 'Yes' : 'No';
  }

  Widget _stepTile(
    BuildContext context, {
    required int number,
    required String title,
    required DiscoveryStatus status,
    required String detail,
    String? sourceUrl,
    String? excerpt,
  }) {
    final theme = Theme.of(context);
    final icon =
        status == DiscoveryStatus.verified
            ? Icons.check_circle
            : status == DiscoveryStatus.unavailable
            ? Icons.help_outline
            : status == DiscoveryStatus.partial
            ? Icons.warning_amber
            : Icons.info_outline;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(child: Text('$number')),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Icon(icon),
                const SizedBox(width: 4),
                Text(status.label),
              ],
            ),
            const SizedBox(height: 8),
            Text(detail),
            if (sourceUrl != null) ...<Widget>[
              const SizedBox(height: 4),
              SelectableText(sourceUrl, style: theme.textTheme.bodySmall),
            ],
            if (excerpt != null && excerpt.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(excerpt, style: theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
