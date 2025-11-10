import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../models.dart';
import '../database_helper.dart';

class SupervisorScanScreen extends StatefulWidget {
  static const route = '/supervisor';
  const SupervisorScanScreen({super.key});

  @override
  State<SupervisorScanScreen> createState() => _SupervisorScanScreenState();
}

class _SupervisorScanScreenState extends State<SupervisorScanScreen> {
  final _secret = 'ORG_SECRET_123';
  bool _handling = false;
  String? _lastError;

  void _onDetect(BarcodeCapture cap) async {
    if (_handling) return;
    final raw = cap.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    
    setState(() {
      _handling = true;
      _lastError = null;
    });
    
    try {
      // Try to verify the QR code
      QrPayload payload;
      try {
        payload = QrPayload.decodeAndVerify(raw, _secret);
      } catch (e) {
        // If verification fails, try to find the QR code in database
        final db = DatabaseHelper.instance;
        final qrRecord = await db.getQRCodeByData(raw);
        
        if (qrRecord != null) {
          // Found in database, use the stored secret
          final storedSecret = qrRecord['secret'] as String;
          payload = QrPayload.decodeAndVerify(raw, storedSecret);
        } else {
          // Not found, try with default secret
          rethrow;
        }
      }
      
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SpotCheckScreen(payload: payload)),
      );
    } catch (e) {
      String errorMsg = 'Invalid QR code';
      if (e.toString().contains('Invalid signature')) {
        errorMsg = 'QR code signature invalid. Secret may not match.';
      } else if (e.toString().contains('FormatException')) {
        errorMsg = 'QR code format is invalid';
      } else {
        errorMsg = 'Error: ${e.toString()}';
      }
      
      if (mounted) {
        setState(() => _lastError = errorMsg);
        await Future.delayed(const Duration(seconds: 3));
      }
    } finally {
      if (mounted) setState(() => _handling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Spot')),
      body: Stack(
        children: [
          MobileScanner(onDetect: _onDetect),
          if (_lastError != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_lastError!, style: const TextStyle(color: Colors.red)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class SpotCheckScreen extends StatefulWidget {
  final QrPayload payload;
  const SpotCheckScreen({super.key, required this.payload});

  @override
  State<SpotCheckScreen> createState() => _SpotCheckScreenState();
}

class _SpotCheckScreenState extends State<SpotCheckScreen> {
  String status = 'CLEAN';
  double rating = 4;
  final note = TextEditingController();

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = context.read<SessionState>();
    final supervisorId = session.username.isNotEmpty ? session.username : 'UNKNOWN';
    
    final now = DateTime.now().toUtc();
    final id = 'SUB-${now.toIso8601String()}';
    final s = Submission(
      submissionId: id,
      timestamp: now,
      supervisorId: supervisorId,
      orgId: widget.payload.orgId,
      floorId: widget.payload.floorId,
      areaId: widget.payload.areaId,
      spotId: widget.payload.spotId,
      spotLabel: widget.payload.label,
      status: status,
      rating: rating.toInt(),
      note: note.text.trim().isEmpty ? null : note.text.trim(),
    );
    
    try {
      final db = DatabaseHelper.instance;
      await db.insertSubmission(s);
      if (!mounted) return;
      Navigator.pop(context, s);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Submission saved successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving submission: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payload;
    return Scaffold(
      appBar: AppBar(title: Text(p.label)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${p.floorId} • ${p.areaId} • ${p.spotId}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Org: ${p.orgId}  •  Issued: ${p.issuedAt.toLocal()}'),
          const Divider(height: 24),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'CLEAN', label: Text('Clean')),
              ButtonSegment(value: 'ISSUE', label: Text('Issue')),
            ],
            selected: {status},
            onSelectionChanged: (s) => setState(() => status = s.first),
          ),
          const SizedBox(height: 12),
          Text('Rating: ${rating.toInt()}'),
          Slider(
            min: 1,
            max: 5,
            divisions: 4,
            value: rating,
            onChanged: (v) => setState(() => rating = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: note,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.check),
            label: const Text('Submit'),
          ),
        ],
      ),
    );
  }
}


