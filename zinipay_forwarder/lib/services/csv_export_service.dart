import 'dart:convert';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../features/sms/models/sms_transaction.dart';

class CsvExportService {
  static final _fmt = NumberFormat('#,##0.00');
  static final _dateFmt = DateFormat('dd/MM/yyyy HH:mm:ss');
  static final _formulaPrefix = RegExp(r'^[\s]*[=+\-@\t\r]');

  /// RT2-10: Neutralizes CSV / Excel formula injection (DDE / =CMD / =HYPERLINK)
  /// and properly RFC-4180 quotes every exported field.
  static String sanitizeCsvCell(String value) {
    final singleLine = value.replaceAll(RegExp(r'[\r\n]+'), ' ');
    final neutralized = _formulaPrefix.hasMatch(singleLine) ? "'$singleLine" : singleLine;
    final escaped = neutralized.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Export transaction list to CSV inside scoped exports/ directory (AUD-021) and trigger system share sheet
  static Future<void> exportAndShare(List<SmsTransaction> transactions) async {
    final csv = _buildCsv(transactions);
    final dir = await getTemporaryDirectory();
    final exportDir = Directory('${dir.path}/exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${exportDir.path}/EasyPay_log_$timestamp.csv');
    await file.writeAsString(csv, encoding: utf8);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'EasyPay SMS Log — $timestamp',
    );
  }

  static String _buildCsv(List<SmsTransaction> txs) {
    final buf = StringBuffer();
    // Header
    buf.writeln('Date,Time,Provider,TrxID,Amount (BDT),Sender,Status,Raw SMS');

    for (final t in txs) {
      final date = _dateFmt.format(t.receivedAt);
      final parts = date.split(' ');
      final d = parts[0];
      final time = parts.length > 1 ? parts[1] : '';
      final amount = _fmt.format(t.amount);
      final status = t.status.name.toUpperCase();

      buf.writeln([
        sanitizeCsvCell(d),
        sanitizeCsvCell(time),
        sanitizeCsvCell(t.provider),
        sanitizeCsvCell(t.trxId),
        sanitizeCsvCell(amount),
        sanitizeCsvCell(t.sender),
        sanitizeCsvCell(status),
        sanitizeCsvCell(t.rawSms),
      ].join(','));
    }
    return buf.toString();
  }

  /// Return CSV string (for preview or custom handling)
  static String generateCsv(List<SmsTransaction> transactions) => _buildCsv(transactions);
}
