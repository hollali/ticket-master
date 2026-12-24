import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../core/motion.dart';

/// Validates and checks in tickets for events owned by the signed-in organizer.
///
/// Access is gated in the UI by role, and enforced server-side by RLS on
/// `tickets`/`bookings` (see `supabase/schema.sql`).
class OrganizerScannerScreen extends StatefulWidget {
  const OrganizerScannerScreen({super.key});
  @override
  State<OrganizerScannerScreen> createState() => _OrganizerScannerScreenState();
}

class _ScanOutcome {
  final bool ok;
  final String title;
  final String detail;
  const _ScanOutcome(this.ok, this.title, this.detail);
}

class _OrganizerScannerScreenState extends State<OrganizerScannerScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  final _manual = TextEditingController();
  bool _busy = false;
  _ScanOutcome? _outcome;
  String? _lastCode;

  @override
  void dispose() {
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  Future<void> _handleCode(String raw) async {
    final code = raw.trim();
    if (code.isEmpty || _busy || code == _lastCode) return;
    _lastCode = code;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _outcome = null;
    });
    try {
      await _controller.stop();
    } catch (_) {
      // Camera may not be running (e.g. web without permission).
    }
    tapHaptic();
    try {
      final client = Supabase.instance.client;
      final row = await client
          .from('tickets')
          .select('id, status, tier_name, bookings!inner(event_id, events!inner(title))')
          .eq('code', code)
          .maybeSingle();

      if (row == null) {
        _show(const _ScanOutcome(false, 'Invalid ticket', 'No ticket matches this code.'));
        return;
      }

      final status = (row['status'] ?? 'unknown').toString();
      final bookings = row['bookings'];
      final eventTitle = bookings is Map && bookings['events'] is Map
          ? (bookings['events']['title'] ?? '').toString()
          : '';

      if (status != 'valid') {
        _show(_ScanOutcome(
          false,
          'Already used',
          'This ticket is "$status".${eventTitle.isNotEmpty ? '\n$eventTitle' : ''}',
        ));
        return;
      }

      final user = client.auth.currentUser;
      await client.from('tickets').update({
        'status': 'used',
        'scanned_at': DateTime.now().toUtc().toIso8601String(),
        'scanned_by': user?.id,
      }).eq('id', row['id']);

      successHaptic();
      _show(_ScanOutcome(
        true,
        'Checked in',
        [
          if (eventTitle.isNotEmpty) eventTitle,
          if (row['tier_name'] != null) row['tier_name'].toString(),
        ].join(' • '),
      ));
    } on PostgrestException catch (e) {
      _show(_ScanOutcome(false, 'Could not check in', e.message));
    } catch (e) {
      _show(_ScanOutcome(false, 'Could not check in', e.toString()));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(_ScanOutcome outcome) {
    if (!mounted) return;
    setState(() => _outcome = outcome);
  }

  void _scanNext() {
    _manual.clear();
    setState(() {
      _outcome = null;
      _lastCode = null;
    });
    _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Check-in scanner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: (capture) {
                      for (final barcode in capture.barcodes) {
                        final value = barcode.rawValue;
                        if (value != null && value.isNotEmpty) {
                          _handleCode(value);
                          break;
                        }
                      }
                    },
                    errorBuilder: (context, error) => _CameraError(message: error.errorCode.name),
                    placeholderBuilder: (context) => Container(
                      color: Colors.black12,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  IgnorePointer(
                    child: Container(
                      margin: const EdgeInsets.all(48),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white70, width: 2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  if (_busy)
                    const ColoredBox(
                      color: Colors.black38,
                      child: Center(child: CircularProgressIndicator(color: Colors.white)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_outcome != null) _OutcomeCard(outcome: _outcome!, onNext: _scanNext),
          const SizedBox(height: 16),
          Text('Or enter a ticket code', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manual,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _handleCode,
                  decoration: const InputDecoration(
                    hintText: 'e.g. A1B2C3D4',
                    prefixIcon: Icon(Icons.confirmation_number_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Check code',
                onPressed: _busy ? null : () => _handleCode(_manual.text),
                icon: const Icon(Icons.check),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutcomeCard extends StatelessWidget {
  final _ScanOutcome outcome;
  final VoidCallback onNext;
  const _OutcomeCard({required this.outcome, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final color = outcome.ok ? AppColors.of(context).success : Theme.of(context).colorScheme.error;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(outcome.ok ? Icons.check_circle : Icons.error, color: color, size: 32),
                const SizedBox(width: 12),
                Expanded(child: Text(outcome.title, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            if (outcome.detail.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(outcome.detail),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onNext,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan next'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  final String message;
  const _CameraError({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 40),
              const SizedBox(height: 8),
              const Text('Camera unavailable', style: TextStyle(color: Colors.white)),
              const SizedBox(height: 4),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 4),
              const Text('Use the code field below instead.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
