import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ui_kit.dart';
import '../../../services/csv_export_service.dart';
import '../../dashboard/providers/agent_provider.dart';
import '../../sms/models/sms_transaction.dart';

class ActivityLogsScreen extends ConsumerStatefulWidget {
  const ActivityLogsScreen({super.key});

  @override
  ConsumerState<ActivityLogsScreen> createState() =>
      _ActivityLogsScreenState();
}

class _ActivityLogsScreenState extends ConsumerState<ActivityLogsScreen> {
  String _selectedProvider = 'All';
  String _selectedStatus = 'All';
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  static const _providers = [
    'All',
    'bKash',
    'Nagad',
    'Rocket',
    'Upay',
    'DBBL',
    'BRAC',
    'IslamiBank',
    'CityBank',
  ];
  static const _statuses = ['All', 'received', 'forwarded', 'failed', 'rejected'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<SmsTransaction> _filtered(List<SmsTransaction> all) {
    return all.where((t) {
      final providerOk =
          _selectedProvider == 'All' || t.provider == _selectedProvider;
      final statusOk =
          _selectedStatus == 'All' || t.status.name == _selectedStatus;
      final q = _searchQuery.toLowerCase();
      final searchOk = q.isEmpty ||
          t.trxId.toLowerCase().contains(q) ||
          t.sender.toLowerCase().contains(q) ||
          t.provider.toLowerCase().contains(q);
      return providerOk && statusOk && searchOk;
    }).toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
  }

  @override
  Widget build(BuildContext context) {
    final agentState = ref.watch(agentProvider);
    final loc = AppLocalizations(agentState.language);
    final isBn = agentState.language == 'bn';
    final all = [...agentState.transactionHistory, ...agentState.offlineQueue];
    final filtered = _filtered(all);
    final currency = NumberFormat('#,##0.00');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BrandWordmark(),
                      const Spacer(),
                      if (all.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.download_rounded),
                          tooltip: 'Export CSV',
                          onPressed: () =>
                              CsvExportService.exportAndShare(all),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isBn ? 'পেমেন্ট' : 'Payments',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${loc.tr('app_name')} · ${all.length} '
                    '${isBn ? 'টি পেমেন্ট' : 'payments'}',
                    style:
                        TextStyle(fontSize: 13.5, color: context.mutedColor),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: isBn
                          ? 'TrxID বা প্রেরক খুঁজুন...'
                          : 'Search TrxID or sender...',
                      prefixIcon: Icon(Icons.search_rounded,
                          color: context.mutedColor),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 19),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  for (final p in _providers) ...[
                    FilterChipPill(
                      label: p,
                      selected: _selectedProvider == p,
                      onTap: () => setState(() => _selectedProvider = p),
                    ),
                    const SizedBox(width: 8),
                  ],
                  for (final s in _statuses.skip(1)) ...[
                    FilterChipPill(
                      label: s,
                      selected: _selectedStatus == s,
                      onTap: () => setState(() => _selectedStatus = s),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
              child: SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${filtered.length} ${isBn ? 'টি রেকর্ড' : 'records'}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.mutedColor,
                      ),
                    ),
                    Text(
                      '৳ ${currency.format(filtered.fold(0.0, (s, t) => s + t.amount))}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.inbox_outlined,
                              size: 48, color: context.mutedColor),
                          const SizedBox(height: 12),
                          Text(
                            isBn
                                ? 'কোনো রেকর্ড পাওয়া যায়নি'
                                : 'No records found',
                            style: TextStyle(color: context.mutedColor),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: 10),
                      itemBuilder: (ctx, i) =>
                          _TrxCard(trx: filtered[i], isBn: isBn),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

(String, Color) statusStyle(SmsStatus s, bool isBn) {
  switch (s) {
    case SmsStatus.forwarded:
    case SmsStatus.matched:
    case SmsStatus.processed:
      return (isBn ? 'সিঙ্ক হয়েছে' : 'Synced', AppTheme.successColor);
    case SmsStatus.failed:
      return (isBn ? 'ব্যর্থ' : 'Failed', AppTheme.errorColor);
    case SmsStatus.rejected:
      return (isBn ? 'বাতিল' : 'Rejected', AppTheme.errorColor);
    case SmsStatus.retrying:
      return (isBn ? 'আবার চেষ্টা' : 'Retrying', AppTheme.warningColor);
    default:
      return (isBn ? 'পেন্ডিং' : 'Pending', AppTheme.warningColor);
  }
}

class _TrxCard extends StatelessWidget {
  final SmsTransaction trx;
  final bool isBn;
  const _TrxCard({required this.trx, required this.isBn});

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat('#,##0.00');
    final (label, color) = statusStyle(trx.status, isBn);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      onTap: () => _showDetail(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GatewayAvatar(provider: trx.provider, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${currency.format(trx.amount)} BDT',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: context.textColor,
                      ),
                    ),
                    Text(
                      trx.provider,
                      style: TextStyle(
                          fontSize: 13, color: context.mutedColor),
                    ),
                  ],
                ),
              ),
              StatusPill(label: label, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'TrxID: ${trx.trxId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              Text(
                DateFormat('d MMM yyyy, h:mm a').format(trx.receivedAt),
                style: TextStyle(fontSize: 12, color: context.mutedColor),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        maxChildSize: 0.95,
        minChildSize: 0.45,
        expand: false,
        builder: (_, ctrl) => _DetailSheet(trx: trx, ctrl: ctrl, isBn: isBn),
      ),
    );
  }
}

class _DetailSheet extends StatelessWidget {
  final SmsTransaction trx;
  final ScrollController ctrl;
  final bool isBn;
  const _DetailSheet(
      {required this.trx, required this.ctrl, required this.isBn});

  @override
  Widget build(BuildContext context) {
    final (label, color) = statusStyle(trx.status, isBn);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: ListView(
        controller: ctrl,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Center(
            child: Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isBn ? 'পেমেন্টের বিবরণ' : 'Payment details',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
            child: Column(
              children: [
                StatusPill(label: label, color: color),
                const SizedBox(height: 14),
                Text(
                  '${NumberFormat('#,##0.00').format(trx.amount)} BDT',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isBn ? 'মোট পেমেন্টের পরিমাণ' : 'Total payment amount',
                  style:
                      TextStyle(fontSize: 13, color: context.mutedColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isBn ? 'লেনদেনের বিবরণ' : 'TRANSACTION DETAILS',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: context.mutedColor,
                  ),
                ),
                const SizedBox(height: 8),
                _row(context, isBn ? 'গেটওয়ে' : 'Payment gateway',
                    trx.provider),
                _row(context, 'TrxID', trx.trxId,
                    mono: true, copyable: true),
                _row(context, isBn ? 'প্রেরক' : 'Sender', trx.sender,
                    copyable: true),
                _row(
                  context,
                  isBn ? 'সময়' : 'Received',
                  DateFormat('d MMM yyyy, h:mm:ss a').format(trx.receivedAt),
                ),
                if (trx.simSlot != null)
                  _row(context, 'SIM', 'SIM ${trx.simSlot! + 1}'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Raw SMS',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 9),
                SelectableText(
                  trx.rawSms,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    height: 1.5,
                    color: context.mutedColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {bool mono = false, bool copyable = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    TextStyle(fontSize: 13.5, color: context.mutedColor)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                fontFamily: mono ? 'monospace' : null,
                color: mono ? AppTheme.primary : context.textColor,
              ),
            ),
          ),
          if (copyable)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.copy_rounded,
                  size: 17, color: context.mutedColor),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(isBn ? 'কপি হয়েছে' : 'Copied')),
                );
              },
            ),
        ],
      ),
    );
  }
}
