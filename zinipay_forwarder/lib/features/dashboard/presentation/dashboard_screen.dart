import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ui_kit.dart';
import '../../../services/telephony_channel_service.dart';
import '../../sms/models/sms_transaction.dart';
import '../../sms/presentation/sms_detail_dialog.dart';
import '../providers/agent_provider.dart';

enum _HomeFilter { all, pending, synced, failed }

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _HomeFilter _filter = _HomeFilter.all;
  String _query = '';

  bool _isPending(SmsTransaction t) =>
      t.status == SmsStatus.received ||
      t.status == SmsStatus.processing ||
      t.status == SmsStatus.retrying;

  bool _isSynced(SmsTransaction t) =>
      t.status == SmsStatus.processed ||
      t.status == SmsStatus.matched ||
      t.status == SmsStatus.forwarded;

  bool _isFailed(SmsTransaction t) =>
      t.status == SmsStatus.failed || t.status == SmsStatus.rejected;

  String _greeting(bool isBn) {
    final hour = DateTime.now().hour;
    if (hour < 12) return isBn ? 'শুভ সকাল,' : 'Good morning,';
    if (hour < 17) return isBn ? 'শুভ অপরাহ্ণ,' : 'Good afternoon,';
    if (hour < 20) return isBn ? 'শুভ সন্ধ্যা,' : 'Good evening,';
    return isBn ? 'শুভ রাত্রি,' : 'Good night,';
  }

  @override
  Widget build(BuildContext context) {
    final agentState = ref.watch(agentProvider);
    final notifier = ref.read(agentProvider.notifier);
    final loc = AppLocalizations(agentState.language);
    final isBn = agentState.language == 'bn';
    final money = NumberFormat('#,##0.00');
    final pending = agentState.offlineQueue.length;

    final allTx = [...agentState.offlineQueue, ...agentState.transactionHistory]
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    final pendingTx = allTx.where(_isPending).toList();
    final syncedTx = allTx.where(_isSynced).toList();
    final failedTx = allTx.where(_isFailed).toList();

    var visible = switch (_filter) {
      _HomeFilter.all => allTx,
      _HomeFilter.pending => pendingTx,
      _HomeFilter.synced => syncedTx,
      _HomeFilter.failed => failedTx,
    };
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      visible = visible
          .where((t) =>
              t.trxId.toLowerCase().contains(q) ||
              t.sender.toLowerCase().contains(q) ||
              t.provider.toLowerCase().contains(q) ||
              t.amount.toString().contains(q))
          .toList();
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => notifier.syncNow(),
          color: AppTheme.primary,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              const BrandWordmark(),
              const SizedBox(height: 16),
              _SmsPermissionBanner(
                language: agentState.language,
                onResync: () => notifier.resyncRecentSms(minutes: 120),
              ),
              // Greeting + sync status card
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: const BoxDecoration(
                            color: AppTheme.primary,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(Icons.storefront_rounded,
                              color: Colors.white, size: 23),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _greeting(isBn),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.mutedColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                agentState.merchantName.isNotEmpty
                                    ? agentState.merchantName
                                    : 'EasyPay Merchant',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                  color: context.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed:
                              agentState.isSyncing ? null : notifier.syncNow,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                          ),
                          icon: agentState.isSyncing
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.sync_rounded, size: 17),
                          label: Text(isBn ? 'সিঙ্ক' : 'Sync'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: agentState.isOnline
                                ? AppTheme.successColor
                                : AppTheme.errorColor,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            agentState.isOnline
                                ? (isBn
                                    ? 'ওয়েবসাইট সংযুক্ত'
                                    : 'Website connected')
                                : (isBn
                                    ? 'ওয়েবসাইট সংযোগ বিচ্ছিন্ন'
                                    : 'Website disconnected'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: context.textColor,
                            ),
                          ),
                        ),
                        if (agentState.latencyMs != null)
                          StatusPill(
                            label: '${agentState.latencyMs}ms',
                            color: AppTheme.infoColor,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 18),
                      child: Text(
                        '${loc.tr('last_synced')}: '
                        '${DateFormat('d MMM, h:mm a').format(agentState.lastSyncedAt)}',
                        style: TextStyle(
                            fontSize: 12.5, color: context.mutedColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Needs review + today received
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SoftCard(
                      borderColor: pending > 0
                          ? AppTheme.warningColor
                          : context.borderColor,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isBn ? 'যাচাই বাকি' : 'Needs review',
                            style: TextStyle(
                                fontSize: 13, color: context.mutedColor),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text(
                                '$pending',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: pending > 0
                                      ? AppTheme.warningColor
                                      : context.textColor,
                                ),
                              ),
                              const SizedBox(width: 9),
                              if (pending > 0)
                                StatusPill(
                                  label: isBn ? 'ব্যবস্থা নিন' : 'Action needed',
                                  color: AppTheme.warningColor,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SoftCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isBn ? 'আজ পেয়েছেন' : 'Today received',
                            style: TextStyle(
                                fontSize: 13, color: context.mutedColor),
                          ),
                          const SizedBox(height: 10),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${money.format(agentState.todayVolume)} BDT',
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                                color: context.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Background service strip
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Icon(
                      agentState.isServiceRunning
                          ? Icons.shield_rounded
                          : Icons.shield_outlined,
                      color: agentState.isServiceRunning
                          ? AppTheme.successColor
                          : AppTheme.errorColor,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.tr('background_service'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: context.textColor,
                            ),
                          ),
                          Text(
                            agentState.isServiceRunning
                                ? loc.tr('service_running')
                                : loc.tr('service_stopped'),
                            style: TextStyle(
                                fontSize: 12.5, color: context.mutedColor),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: agentState.isServiceRunning,
                      onChanged: (v) =>
                          notifier.setBackgroundServiceRunning(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SectionTitle(title: isBn ? 'SMS বার্তা' : 'SMS messages'),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  hintText: isBn
                      ? 'TrxID, প্রেরক বা পরিমাণ খুঁজুন...'
                      : 'Search TrxID, sender, or amount...',
                  prefixIcon:
                      Icon(Icons.search_rounded, color: context.mutedColor),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChipPill(
                      label: isBn ? 'সব' : 'All',
                      count: allTx.length,
                      selected: _filter == _HomeFilter.all,
                      onTap: () =>
                          setState(() => _filter = _HomeFilter.all),
                    ),
                    const SizedBox(width: 8),
                    FilterChipPill(
                      label: isBn ? 'পেন্ডিং' : 'Pending',
                      count: pendingTx.length,
                      countColor: AppTheme.warningColor,
                      selected: _filter == _HomeFilter.pending,
                      onTap: () =>
                          setState(() => _filter = _HomeFilter.pending),
                    ),
                    const SizedBox(width: 8),
                    FilterChipPill(
                      label: isBn ? 'সিঙ্ক হয়েছে' : 'Synced',
                      count: syncedTx.length,
                      countColor: AppTheme.successColor,
                      selected: _filter == _HomeFilter.synced,
                      onTap: () =>
                          setState(() => _filter = _HomeFilter.synced),
                    ),
                    const SizedBox(width: 8),
                    FilterChipPill(
                      label: isBn ? 'ব্যর্থ' : 'Failed',
                      count: failedTx.length,
                      countColor: AppTheme.errorColor,
                      selected: _filter == _HomeFilter.failed,
                      onTap: () =>
                          setState(() => _filter = _HomeFilter.failed),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined,
                          size: 40, color: context.mutedColor),
                      const SizedBox(height: 12),
                      Text(
                        isBn
                            ? 'এখনো কোনো পেমেন্ট SMS আসেনি'
                            : 'No payment SMS yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isBn
                            ? 'পেমেন্ট এলে এখানে সঙ্গে সঙ্গে দেখা যাবে'
                            : 'Payments will appear here as they arrive',
                        style: TextStyle(
                            fontSize: 12.5, color: context.mutedColor),
                      ),
                    ],
                  ),
                )
              else
                for (final tx in visible.take(30)) ...[
                  _PaymentCard(tx: tx, isBn: isBn),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final SmsTransaction tx;
  final bool isBn;
  const _PaymentCard({required this.tx, required this.isBn});

  (String, Color) get _status {
    switch (tx.status) {
      case SmsStatus.matched:
      case SmsStatus.processed:
      case SmsStatus.forwarded:
        return (isBn ? 'সিঙ্ক হয়েছে' : 'Synced', AppTheme.successColor);
      case SmsStatus.failed:
      case SmsStatus.rejected:
        return (isBn ? 'ব্যর্থ' : 'Failed', AppTheme.errorColor);
      case SmsStatus.retrying:
        return (isBn ? 'আবার চেষ্টা' : 'Retrying', AppTheme.warningColor);
      default:
        return (isBn ? 'পেন্ডিং' : 'Pending', AppTheme.warningColor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat('#,##0.00');
    final (label, color) = _status;
    return SoftCard(
      padding: const EdgeInsets.all(16),
      onTap: () => showDialog(
        context: context,
        builder: (_) => SmsDetailDialog(transaction: tx),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GatewayAvatar(provider: tx.provider),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tx.provider,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: context.textColor,
                        ),
                      ),
                    ),
                    Text(
                      '৳ ${money.format(tx.amount)}',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: context.textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'TrxID · ${tx.trxId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5, color: context.mutedColor),
                      ),
                    ),
                    StatusPill(label: label, color: color),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${tx.simSlot != null ? 'SIM ${tx.simSlot! + 1} · ' : ''}'
                  '${DateFormat('d MMM, h:mm a').format(tx.receivedAt)}',
                  style:
                      TextStyle(fontSize: 12.5, color: context.mutedColor),
                ),
                if (tx.rawSms.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    tx.rawSms,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 12.5, color: context.mutedColor),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmsPermissionBanner extends StatefulWidget {
  final String language;
  final Future<int> Function() onResync;

  const _SmsPermissionBanner({
    required this.language,
    required this.onResync,
  });

  @override
  State<_SmsPermissionBanner> createState() => _SmsPermissionBannerState();
}

class _SmsPermissionBannerState extends State<_SmsPermissionBanner>
    with WidgetsBindingObserver {
  final TelephonyChannelService _telephony = TelephonyChannelService();
  bool _smsGranted = true;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final granted = await _telephony.isSmsPermissionGranted();
    if (!mounted) return;
    setState(() {
      _smsGranted = granted;
      _checked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || _smsGranted) return const SizedBox.shrink();
    final isBn = widget.language == 'bn';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: SoftCard(
        borderColor: AppTheme.errorColor.withValues(alpha: 0.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: AppTheme.errorColor, size: 21),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isBn ? 'SMS পারমিশন বন্ধ আছে' : 'SMS permission required',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppTheme.errorColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              isBn
                  ? 'Android 13-15 ফোনে App Info খুলে উপরের ডান কোণার মেনু থেকে Allow restricted settings অন করুন, তারপর Permissions থেকে SMS Allow দিন।'
                  : 'On Android 13-15, open App Settings, tap the top-right menu, allow restricted settings, then enable Permissions, SMS, Allow.',
              style: TextStyle(
                  fontSize: 12.5, color: context.mutedColor, height: 1.45),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.errorColor,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  onPressed: () async {
                    await _telephony.requestSmsPermissions();
                    await Future.delayed(const Duration(milliseconds: 500));
                    await _checkPermission();
                  },
                  icon: const Icon(Icons.sms_rounded, size: 16),
                  label: Text(isBn ? 'SMS পারমিশন দিন' : 'Allow SMS'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _telephony.openAppSettings(),
                  icon: const Icon(Icons.settings_rounded, size: 16),
                  label: Text(isBn ? 'App Settings' : 'Open App Settings'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
