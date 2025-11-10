import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../database_helper.dart';
import 'generate_qr_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  static const route = '/admin';
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<Submission> _submissions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
  }

  Future<void> _loadSubmissions() async {
    setState(() => _isLoading = true);
    try {
      final db = DatabaseHelper.instance;
      final submissions = await db.getSubmissions();
      if (mounted) {
        setState(() {
          _submissions = submissions;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading submissions: $e')),
        );
      }
    }
  }

  Future<void> _exportMonthlyExcel() async {
    final now = DateTime.now();
    final year = now.year;
    final month = now.month;

    try {
      final db = DatabaseHelper.instance;
      final monthlySubmissions = await db.getMonthlySubmissions(year, month);

      if (monthlySubmissions.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No data for this month')),
        );
        return;
      }

      final excel = Excel.createExcel();
      excel.delete('Sheet1');
      final sheet = excel['Monthly Report'];

      // Headers
      final headers = [
        'Submission ID',
        'Timestamp',
        'Supervisor ID',
        'Org ID',
        'Floor ID',
        'Area ID',
        'Spot ID',
        'Spot Label',
        'Status',
        'Rating',
        'Note',
      ];

      for (int i = 0; i < headers.length; i++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0)).value = TextCellValue(headers[i]);
      }

      // Data rows
      for (int i = 0; i < monthlySubmissions.length; i++) {
        final s = monthlySubmissions[i];
        final row = [
          s.submissionId,
          DateFormat('yyyy-MM-dd HH:mm:ss').format(s.timestamp.toLocal()),
          s.supervisorId,
          s.orgId,
          s.floorId,
          s.areaId,
          s.spotId,
          s.spotLabel,
          s.status,
          s.rating?.toString() ?? '',
          s.note ?? '',
        ];

        for (int j = 0; j < row.length; j++) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: j, rowIndex: i + 1)).value = TextCellValue(row[j]);
        }
      }

      final dir = await getTemporaryDirectory();
      final fileName = 'cleanvisor_${year}_${month.toString().padLeft(2, '0')}.xlsx';
      final file = File('${dir.path}/$fileName');
      final excelBytes = excel.save();
      if (excelBytes != null) {
        await file.writeAsBytes(excelBytes);
        if (!mounted) return;
        await Share.shareXFiles([XFile(file.path)], text: 'CleanVisor Monthly Report');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting: $e')),
      );
    }
  }

  void _addFromScan() async {
    final result = await Navigator.pushNamed(context, '/supervisor');
    if (!mounted) return;
    if (result is Submission) {
      try {
        final db = DatabaseHelper.instance;
        await db.insertSubmission(result);
        await _loadSubmissions();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving submission: $e')),
        );
      }
    }
  }

  Future<void> _showQRCodes() async {
    try {
      final db = DatabaseHelper.instance;
      final qrCodes = await db.getQRCodes();
      
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Stored QR Codes'),
          content: SizedBox(
            width: double.maxFinite,
            child: qrCodes.isEmpty
                ? const Text('No QR codes generated yet.')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: qrCodes.length,
                    itemBuilder: (context, index) {
                      final qr = qrCodes[index];
                      return ListTile(
                        title: Text(qr['spot_label'] as String),
                        subtitle: Text(
                          '${qr['floor_id']} • ${qr['area_id']} • ${qr['spot_id']}\n'
                          'Created: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(qr['created_at'] as String))}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: qr['qr_data'] as String));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('QR data copied to clipboard')),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading QR codes: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cleaned = _submissions.where((s) => s.status == 'CLEAN').length;
    final issues = _submissions.where((s) => s.status == 'ISSUE').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            onPressed: _showQRCodes,
            icon: const Icon(Icons.qr_code_2),
            tooltip: 'View QR Codes',
          ),
          IconButton(
            onPressed: _exportMonthlyExcel,
            icon: const Icon(Icons.table_view),
            tooltip: 'Export Monthly Excel',
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, GenerateQrScreen.route),
            icon: const Icon(Icons.qr_code),
            tooltip: 'Generate QR',
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            onPressed: _addFromScan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan'),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.extended(
            onPressed: _loadSubmissions,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _KpiCard(title: 'Total', value: _submissions.length.toString(), color: Colors.blue),
                    _KpiCard(title: 'Clean', value: '$cleaned', color: Colors.green),
                    _KpiCard(title: 'Issues', value: '$issues', color: Colors.red),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Submissions'),
                        trailing: Text(
                          '${DateFormat('MMMM yyyy').format(DateTime.now())}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      const Divider(height: 1),
                      if (_submissions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No submissions yet. Use Scan to add.'),
                        )
                      else
                        ..._submissions.map(
                          (s) => ListTile(
                            leading: Icon(
                              s.status == 'CLEAN' ? Icons.check_circle : Icons.error,
                              color: s.status == 'CLEAN' ? Colors.green : Colors.red,
                            ),
                            title: Text('${s.spotLabel} • ${s.status}'),
                            subtitle: Text('${s.floorId} • ${s.areaId} • ${s.spotId}\n${DateFormat('yyyy-MM-dd HH:mm').format(s.timestamp.toLocal())}'),
                            isThreeLine: true,
                            trailing: Text('#${s.submissionId.split('SUB-').last}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  const _KpiCard({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: Card(
        color: color.withOpacity(0.08),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(title, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}




