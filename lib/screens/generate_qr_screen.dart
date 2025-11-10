import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../database_helper.dart';

class GenerateQrScreen extends StatefulWidget {
  static const route = '/generate-qr';
  const GenerateQrScreen({super.key});

  @override
  State<GenerateQrScreen> createState() => _GenerateQrScreenState();
}

class _GenerateQrScreenState extends State<GenerateQrScreen> {
  final _orgId = TextEditingController(text: 'cleanvisor-001');
  final _floorId = TextEditingController(text: 'F-01');
  final _areaId = TextEditingController(text: 'A-01');
  final _spotId = TextEditingController(text: 'SP-0001');
  final _label = TextEditingController(text: '1st Floor Lobby – Spot 1');
  final _secret = TextEditingController(text: 'ORG_SECRET_123');
  String? _payload;

  @override
  void dispose() {
    _orgId.dispose();
    _floorId.dispose();
    _areaId.dispose();
    _spotId.dispose();
    _label.dispose();
    _secret.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_orgId.text.trim().isEmpty ||
        _floorId.text.trim().isEmpty ||
        _areaId.text.trim().isEmpty ||
        _spotId.text.trim().isEmpty ||
        _label.text.trim().isEmpty ||
        _secret.text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    try {
      final unsigned = QrPayload(
        v: 1,
        orgId: _orgId.text.trim(),
        floorId: _floorId.text.trim(),
        areaId: _areaId.text.trim(),
        spotId: _spotId.text.trim(),
        label: _label.text.trim(),
        issuedAt: DateTime.now().toUtc(),
        sig: '',
      ).toMapUnsigned();

      final sig = QrPayload.sign(unsigned, _secret.text.trim());
      final payload = QrPayload(
        v: 1,
        orgId: _orgId.text.trim(),
        floorId: _floorId.text.trim(),
        areaId: _areaId.text.trim(),
        spotId: _spotId.text.trim(),
        label: _label.text.trim(),
        issuedAt: DateTime.now().toUtc(),
        sig: sig,
      );
      
      final qrData = payload.encode();
      final qrId = 'QR-${_spotId.text.trim()}-${DateTime.now().millisecondsSinceEpoch}';
      
      // Get current user email if available
      final session = context.read<SessionState>();
      final createdBy = session.username.isNotEmpty ? session.username : null;

      // Store QR code in database
      final db = DatabaseHelper.instance;
      await db.insertQRCode(
        qrId: qrId,
        qrData: qrData,
        orgId: _orgId.text.trim(),
        floorId: _floorId.text.trim(),
        areaId: _areaId.text.trim(),
        spotId: _spotId.text.trim(),
        spotLabel: _label.text.trim(),
        secret: _secret.text.trim(),
        createdBy: createdBy,
      );

      if (!mounted) return;
      setState(() => _payload = qrData);
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('QR code generated and saved!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error generating QR: $e')),
      );
    }
  }

  Future<void> _saveQRCode() async {
    if (_payload == null) return;

    try {
      // Generate QR code image
      final painter = QrPainter(
        data: _payload!,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
        color: Colors.black,
        emptyColor: Colors.white,
      );

      // Create image
      const size = 800.0; // High resolution for printing
      final picRecorder = ui.PictureRecorder();
      final canvas = Canvas(picRecorder);
      painter.paint(canvas, const Size(size, size));
      final picture = picRecorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      // Save to file
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'QR_${_spotId.text.trim()}_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(pngBytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('QR code saved to: $fileName'),
          action: SnackBarAction(
            label: 'Share',
            onPressed: () => _shareFile(file),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving QR code: $e')),
      );
    }
  }

  Future<void> _shareQRCode() async {
    if (_payload == null) return;

    try {
      // Generate QR code image
      final painter = QrPainter(
        data: _payload!,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
        color: Colors.black,
        emptyColor: Colors.white,
      );

      // Create image
      const size = 800.0;
      final picRecorder = ui.PictureRecorder();
      final canvas = Canvas(picRecorder);
      painter.paint(canvas, const Size(size, size));
      final picture = picRecorder.endRecording();
      final image = await picture.toImage(size.toInt(), size.toInt());
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      // Save to temporary file and share
      final directory = await getTemporaryDirectory();
      final fileName = 'QR_${_spotId.text.trim()}_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(pngBytes);

      await _shareFile(file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sharing QR code: $e')),
      );
    }
  }

  Future<void> _shareFile(File file) async {
    try {
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'QR Code for ${_label.text.trim()}',
        subject: 'CleanVisor QR Code',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sharing: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Generate QR')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _orgId, decoration: const InputDecoration(labelText: 'Org ID')),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: TextField(controller: _floorId, decoration: const InputDecoration(labelText: 'Floor ID'))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: _areaId, decoration: const InputDecoration(labelText: 'Area ID'))),
            ],
          ),
          const SizedBox(height: 8),
          TextField(controller: _spotId, decoration: const InputDecoration(labelText: 'Spot ID')),
          const SizedBox(height: 8),
          TextField(controller: _label, decoration: const InputDecoration(labelText: 'Label')),
          const SizedBox(height: 8),
          TextField(controller: _secret, decoration: const InputDecoration(labelText: 'Signing Secret')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _generate,
            child: const Text('Generate & Save'),
          ),
          const SizedBox(height: 16),
          if (_payload != null)
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: QrImageView(
                    data: _payload!,
                    size: 280,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.H,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        _payload!,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _payload!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('QR data copied to clipboard')),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'QR code saved to database. You can scan this code now.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.green,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _saveQRCode,
                      icon: const Icon(Icons.download),
                      label: const Text('Download'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _shareQRCode,
                      icon: const Icon(Icons.share),
                      label: const Text('Share'),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}


