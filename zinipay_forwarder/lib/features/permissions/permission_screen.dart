import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/ui_kit.dart';
import '../../core/localization/app_localizations.dart';
import '../../services/telephony_channel_service.dart';
import '../dashboard/presentation/agent_shell.dart';
import '../dashboard/providers/agent_provider.dart';

class PermissionScreen extends ConsumerStatefulWidget {
  const PermissionScreen({super.key});

  @override
  ConsumerState<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends ConsumerState<PermissionScreen> with WidgetsBindingObserver {
  final TelephonyChannelService _telephony = TelephonyChannelService();
  bool _smsGranted = false;
  bool _notificationsGranted = false;
  bool _batteryRequested = false;

  bool get _readyToContinue => _smsGranted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _refreshPermissions() async {
    final sms = await _telephony.isSmsPermissionGranted();
    final notif = await _telephony.isNotificationListenerEnabled();
    if (!mounted) return;
    setState(() {
      _smsGranted = sms;
      _notificationsGranted = notif;
    });
  }

  Future<void> _requestSms() async {
    await _telephony.requestSmsPermissions();
    await Future.delayed(const Duration(milliseconds: 500));
    await _refreshPermissions();
    if (!_smsGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Android 13-15: Open App Settings -> top-right ⋮ -> Allow restricted settings -> Permissions -> SMS -> Allow'),
          duration: Duration(seconds: 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final agentState = ref.watch(agentProvider);
    final loc = AppLocalizations(agentState.language);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const BrandWordmark(),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.tr('required_permissions'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                loc.tr('permission_desc'),
                style: TextStyle(color: Colors.grey.shade400, fontSize: 13),
              ),
              const SizedBox(height: 18),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _readyToContinue
                      ? const Color(0xFF12B76A).withValues(alpha: 0.12)
                      : const Color(0xFFF04438).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _readyToContinue ? const Color(0xFF12B76A) : const Color(0xFFF04438),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _readyToContinue ? Icons.check_circle : Icons.warning,
                      color: _readyToContinue ? const Color(0xFF12B76A) : const Color(0xFFF04438),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Device Status', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          Text(
                            _readyToContinue ? 'READY' : loc.tr('status_not_ready'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: _readyToContinue ? const Color(0xFF12B76A) : const Color(0xFFF04438),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              _PermissionRow(
                title: loc.tr('sms_access'),
                isGranted: _smsGranted,
                grantedLabel: loc.tr('granted'),
                neededLabel: loc.tr('required'),
                onTap: _requestSms,
              ),
              _PermissionRow(
                title: loc.tr('notifications'),
                isGranted: _notificationsGranted,
                grantedLabel: loc.tr('granted'),
                neededLabel: loc.tr('needs_setup'),
                onTap: () => _telephony.openNotificationListenerSettings(),
              ),
              _PermissionRow(
                title: loc.tr('battery_optimization'),
                isGranted: _batteryRequested,
                grantedLabel: loc.tr('granted'),
                neededLabel: loc.tr('needs_setup'),
                onTap: () async {
                  await _telephony.requestBatteryOptimization();
                  if (mounted) setState(() => _batteryRequested = true);
                },
              ),

              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _telephony.openAppSettings(),
                icon: const Icon(Icons.settings, size: 16),
                label: const Text('Open App Settings (Android 13-15 Restricted Settings)'),
              ),

              const Spacer(),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _readyToContinue ? const Color(0xFF12B76A) : const Color(0xFF1D6FF2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const AgentShell()),
                  );
                },
                child: Text(
                  _readyToContinue ? 'Continue to Dashboard' : 'Continue Anyway',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String title;
  final bool isGranted;
  final String grantedLabel;
  final String neededLabel;
  final VoidCallback onTap;

  const _PermissionRow({
    required this.title,
    required this.isGranted,
    required this.grantedLabel,
    required this.neededLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isGranted
                    ? const Color(0xFF12B76A).withValues(alpha: 0.15)
                    : Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isGranted ? grantedLabel : neededLabel,
                style: TextStyle(
                  color: isGranted ? const Color(0xFF12B76A) : Colors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
