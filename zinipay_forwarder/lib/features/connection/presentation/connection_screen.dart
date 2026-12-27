import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ui_kit.dart';
import '../../dashboard/providers/agent_provider.dart';
import '../../pairing/pairing_screen.dart';

class ConnectionScreen extends ConsumerWidget {
  const ConnectionScreen({super.key});

  void _confirmDisconnect(
      BuildContext context, WidgetRef ref, AppLocalizations loc) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(loc.tr('disconnect_confirm_title')),
        content: Text(loc.tr('disconnect_confirm_desc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(loc.tr('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              await ref.read(agentProvider.notifier).disconnectDevice();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const PairingScreen()),
                  (route) => false,
                );
              }
            },
            child: Text(loc.tr('disconnect')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agentState = ref.watch(agentProvider);
    final notifier = ref.read(agentProvider.notifier);
    final loc = AppLocalizations(agentState.language);
    final isBn = agentState.language == 'bn';
    final timeFormat = DateFormat('h:mm a');

    final senders = <(String, String, String, bool)>[
      ('bkash', 'bKash', 'bKash', agentState.bkashActive),
      ('nagad', 'Nagad', 'NAGAD', agentState.nagadActive),
      ('rocket', 'Rocket', '16216', agentState.rocketActive),
      ('upay', 'Upay', 'UPAY', agentState.upayActive),
      ('dbbl', 'DBBL', 'DBBL', agentState.dbblActive),
      ('brac', 'BRAC', 'BRAC Bank', agentState.bracActive),
      ('islami', 'IslamiBank', 'Islami Bank', agentState.islamiActive),
      ('citybank', 'CityBank', 'City Bank', agentState.cityBankActive),
    ];
    final activeCount = senders.where((s) => s.$4).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            const BrandWordmark(),
            const SizedBox(height: 18),
            SoftCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              isBn ? 'SMS প্রেরক' : 'SMS Senders',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.3,
                                color: context.textColor,
                              ),
                            ),
                            const SizedBox(width: 9),
                            StatusPill(
                              label:
                                  '$activeCount ${isBn ? 'সক্রিয়' : 'active'}',
                              color: AppTheme.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          isBn
                              ? 'যে প্রেরকের পেমেন্ট SMS সিঙ্ক হবে তা বেছে নিন'
                              : 'Choose which senders can sync payment SMS',
                          style: TextStyle(
                              fontSize: 13, color: context.mutedColor),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: agentState.isSyncing ? null : notifier.syncNow,
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppTheme.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final sender in senders) ...[
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(
                  children: [
                    GatewayAvatar(provider: sender.$2, size: 42),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sender.$3,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: context.textColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isBn
                                ? 'এই প্রেরকের পেমেন্ট SMS সিঙ্ক হতে পারবে'
                                : 'Eligible payment messages from this sender can sync',
                            style: TextStyle(
                                fontSize: 12.5, color: context.mutedColor),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: sender.$4,
                      onChanged: (v) =>
                          notifier.toggleProvider(sender.$1, v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          loc.tr('connected_merchant'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      StatusPill(
                        label: agentState.isOnline ? 'Active' : 'Offline',
                        color: agentState.isOnline
                            ? AppTheme.successColor
                            : AppTheme.errorColor,
                        icon: Icons.circle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    label: loc.tr('business_name'),
                    value: agentState.merchantName.isNotEmpty
                        ? agentState.merchantName
                        : 'Not paired',
                  ),
                  _InfoRow(
                    label: loc.tr('merchant_id'),
                    value: agentState.merchantId.isNotEmpty
                        ? agentState.merchantId
                        : 'Unassigned',
                  ),
                  _InfoRow(
                      label: loc.tr('backend_url'),
                      value: agentState.backendUrl),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.tr('device_information'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                      label: loc.tr('device_id'),
                      value: agentState.deviceId),
                  _InfoRow(
                    label: loc.tr('device_name'),
                    value: agentState.deviceName.isNotEmpty
                        ? agentState.deviceName
                        : 'Hardware Telephony Agent',
                  ),
                  _InfoRow(
                    label: loc.tr('android_version'),
                    value: agentState.androidVersion.isNotEmpty
                        ? agentState.androidVersion
                        : 'Android OS',
                  ),
                  _InfoRow(
                    label: loc.tr('last_synced'),
                    value: timeFormat.format(agentState.lastSyncedAt),
                  ),
                  _InfoRow(
                    label: 'Status',
                    value: agentState.isOnline
                        ? loc.tr('status_online')
                        : loc.tr('status_offline'),
                    valueColor: agentState.isOnline
                        ? AppTheme.successColor
                        : AppTheme.errorColor,
                  ),
                  if (agentState.latencyMs != null)
                    _InfoRow(
                      label: loc.tr('latency'),
                      value: '${agentState.latencyMs}ms',
                      valueColor: AppTheme.infoColor,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    AppTheme.errorColor.withValues(alpha: 0.12),
                foregroundColor: AppTheme.errorColor,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: () => _confirmDisconnect(context, ref, loc),
              icon: const Icon(Icons.link_off_rounded),
              label: Text(loc.tr('disconnect')),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13.5, color: context.mutedColor),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: valueColor ?? context.textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
