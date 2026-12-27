import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ui_kit.dart';
import '../../../services/biometric_service.dart';
import '../../../services/csv_export_service.dart';
import '../../../services/soundbox_service.dart';
import '../../../services/telemetry_service.dart';
import '../../../services/telephony_channel_service.dart';
import '../../../services/update_service.dart';
import '../../dashboard/providers/agent_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> with WidgetsBindingObserver {
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  bool _soundboxEnabled = true;
  bool _smsPermissionGranted = true;
  bool _notifListenerEnabled = false;
  DeviceTelemetry? _telemetry;

  final SoundboxService _soundbox = SoundboxService();
  final TelephonyChannelService _telephony = TelephonyChannelService();
  final TelemetryService _telemetryService = TelemetryService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadState();
    }
  }

  Future<void> _loadState() async {
    final available = await BiometricService.isAvailable();
    final enabled = await BiometricService.isEnabled();
    final soundbox = await _soundbox.isEnabled();
    final smsOk = await _telephony.isSmsPermissionGranted();
    final notifOk = await _telephony.isNotificationListenerEnabled();
    final telemetry = await _telemetryService.sampleTelemetry();

    if (mounted) {
      setState(() {
        _biometricAvailable = available;
        _biometricEnabled = enabled;
        _soundboxEnabled = soundbox;
        _smsPermissionGranted = smsOk;
        _notifListenerEnabled = notifOk;
        _telemetry = telemetry;
      });
    }
  }

  Future<void> _toggleBiometric(bool val) async {
    // AUD-021: Require biometric verification BOTH to enable AND to disable Biometric Lock
    final ok = await BiometricService.authenticate(
      reason: val ? 'Biometric lock চালু করতে প্রমাণ করুন' : 'Biometric lock বন্ধ করতে প্রমাণ করুন',
    );
    if (!ok) return;
    await BiometricService.setEnabled(val);
    if (mounted) setState(() => _biometricEnabled = val);
  }

  @override
  Widget build(BuildContext context) {
    final agentState = ref.watch(agentProvider);
    final isBn = agentState.language == 'bn';
    final allTrx = [...agentState.transactionHistory, ...agentState.offlineQueue];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? AppTheme.darkCard : Colors.white;
    final borderColor = isDark ? AppTheme.darkBorder : AppTheme.lightBorder;
    final mutedColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const BrandWordmark(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          // ── 1. Permissions & Background ──────────────────────────────────
          _GroupTitle(isBn ? 'পারমিশন ও ব্যাকগ্রাউন্ড' : 'Permissions & Sync'),
          _SettingsGroupCard(
            color: cardColor,
            borderColor: borderColor,
            children: [
              _ActionRow(
                icon: Icons.sms_outlined,
                iconColor: _smsPermissionGranted ? const Color(0xFF12B76A) : const Color(0xFFF04438),
                title: isBn ? 'SMS অ্যাক্সেস' : 'SMS Access',
                trailing: _StatusPill(
                  active: _smsPermissionGranted,
                  activeLabel: isBn ? 'চালু' : 'ON',
                  inactiveLabel: isBn ? 'বন্ধ' : 'OFF',
                ),
                onTap: () async {
                  if (!_smsPermissionGranted) {
                    await _telephony.requestSmsPermissions();
                  } else {
                    await _telephony.openAppSettings();
                  }
                  await Future.delayed(const Duration(milliseconds: 500));
                  _loadState();
                },
              ),
              _ThinDivider(borderColor),
              _ActionRow(
                icon: Icons.notifications_active_outlined,
                iconColor: _notifListenerEnabled ? const Color(0xFF12B76A) : const Color(0xFFF79009),
                title: isBn ? 'অ্যাপ নোটিফিকেশন অ্যাক্সেস' : 'App Notification Access',
                trailing: _StatusPill(
                  active: _notifListenerEnabled,
                  activeLabel: isBn ? 'চালু' : 'ON',
                  inactiveLabel: isBn ? 'চালু করুন' : 'Enable',
                ),
                onTap: () async {
                  await _telephony.openNotificationListenerSettings();
                },
              ),
              _ThinDivider(borderColor),
              _ActionRow(
                icon: Icons.battery_charging_full_rounded,
                iconColor: const Color(0xFF1D6FF2),
                title: isBn ? '২৪/৭ ব্যাটারি অপটিমাইজেশন' : '24/7 Battery Optimization',
                trailing: Icon(Icons.chevron_right_rounded, size: 20, color: mutedColor),
                onTap: () async {
                  await _telephony.requestBatteryOptimization();
                },
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── 2. Payment Channels (MFS + Collapsible Banks) ────────────────
          _GroupTitle(isBn ? 'পেমেন্ট মাধ্যম' : 'Payment Channels'),
          _SettingsGroupCard(
            color: cardColor,
            borderColor: borderColor,
            children: [
              _CompactChannelRow(
                name: 'bKash',
                color: const Color(0xFFE2136E),
                value: agentState.bkashActive,
                onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('bkash', v),
              ),
              _ThinDivider(borderColor),
              _CompactChannelRow(
                name: 'Nagad',
                color: const Color(0xFFF7941D),
                value: agentState.nagadActive,
                onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('nagad', v),
              ),
              _ThinDivider(borderColor),
              _CompactChannelRow(
                name: 'Rocket',
                color: const Color(0xFF8C3494),
                value: agentState.rocketActive,
                onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('rocket', v),
              ),
              _ThinDivider(borderColor),
              _CompactChannelRow(
                name: 'Upay',
                color: const Color(0xFF00A3E0),
                value: agentState.upayActive,
                onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('upay', v),
              ),
              _ThinDivider(borderColor),
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_balance_outlined, size: 20, color: Color(0xFF1D6FF2)),
                  title: Text(
                    isBn ? 'ব্যাংকসমূহ (DBBL, BRAC, IBBL, City)' : 'Banks (DBBL, BRAC, IBBL, City)',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  children: [
                    _ThinDivider(borderColor),
                    _CompactChannelRow(
                      name: 'DBBL',
                      color: const Color(0xFF005BAC),
                      value: agentState.dbblActive,
                      onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('dbbl', v),
                    ),
                    _ThinDivider(borderColor),
                    _CompactChannelRow(
                      name: 'BRAC Bank',
                      color: const Color(0xFFE31837),
                      value: agentState.bracActive,
                      onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('brac', v),
                    ),
                    _ThinDivider(borderColor),
                    _CompactChannelRow(
                      name: 'Islami Bank',
                      color: const Color(0xFF006400),
                      value: agentState.islamiActive,
                      onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('islami', v),
                    ),
                    _ThinDivider(borderColor),
                    _CompactChannelRow(
                      name: 'City Bank',
                      color: const Color(0xFF003087),
                      value: agentState.cityBankActive,
                      onChanged: (v) => ref.read(agentProvider.notifier).toggleProvider('citybank', v),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── 3. Preferences ───────────────────────────────────────────────
          _GroupTitle(isBn ? 'অ্যাপ পছন্দ' : 'Preferences'),
          _SettingsGroupCard(
            color: cardColor,
            borderColor: borderColor,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.translate_rounded, size: 20, color: Color(0xFF1D6FF2)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(isBn ? 'ভাষা' : 'Language', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    ),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 10)),
                      ),
                      segments: const [
                        ButtonSegment(value: 'bn', label: Text('বাংলা', style: TextStyle(fontSize: 12))),
                        ButtonSegment(value: 'en', label: Text('EN', style: TextStyle(fontSize: 12))),
                      ],
                      selected: {agentState.language},
                      onSelectionChanged: (s) {
                        if (s.isNotEmpty) ref.read(agentProvider.notifier).setLanguage(s.first);
                      },
                    ),
                  ],
                ),
              ),
              _ThinDivider(borderColor),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.dark_mode_outlined, size: 20, color: Color(0xFF1D6FF2)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(isBn ? 'থিম' : 'Theme', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    ),
                    DropdownButton<String>(
                      value: agentState.themeMode,
                      underline: const SizedBox(),
                      isDense: true,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                      items: [
                        DropdownMenuItem(value: 'system', child: Text(isBn ? 'সিস্টেম' : 'System')),
                        DropdownMenuItem(value: 'dark', child: Text(isBn ? 'ডার্ক' : 'Dark')),
                        DropdownMenuItem(value: 'light', child: Text(isBn ? 'লাইট' : 'Light')),
                      ],
                      onChanged: (v) {
                        if (v != null) ref.read(agentProvider.notifier).setThemeMode(v);
                      },
                    ),
                  ],
                ),
              ),
              _ThinDivider(borderColor),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.volume_up_outlined, size: 20, color: Color(0xFF12B76A)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(isBn ? 'ভয়েস সাউন্ডবক্স' : 'Voice Soundbox', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    ),
                    IconButton(
                      tooltip: isBn ? 'টেস্ট ভয়েস' : 'Test Voice',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.play_circle_outline_rounded, size: 20, color: Color(0xFF1D6FF2)),
                      onPressed: () => _soundbox.testAnnouncement(),
                    ),
                    Switch.adaptive(
                      value: _soundboxEnabled,
                      activeColor: const Color(0xFF12B76A),
                      onChanged: (val) async {
                        await _soundbox.setEnabled(val);
                        setState(() => _soundboxEnabled = val);
                      },
                    ),
                  ],
                ),
              ),
              if (_biometricAvailable) ...[
                _ThinDivider(borderColor),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.fingerprint_rounded, size: 20, color: Color(0xFF1D6FF2)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(isBn ? 'বায়োমেট্রিক লক' : 'Biometric Lock', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ),
                      Switch.adaptive(
                        value: _biometricEnabled,
                        activeColor: const Color(0xFF1D6FF2),
                        onChanged: _toggleBiometric,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),

          // ── 4. Data & Device ─────────────────────────────────────────────
          _GroupTitle(isBn ? 'ডেটা ও ডিভাইস' : 'Data & Device'),
          _SettingsGroupCard(
            color: cardColor,
            borderColor: borderColor,
            children: [
              _ActionRow(
                icon: Icons.file_download_outlined,
                iconColor: const Color(0xFF1D6FF2),
                title: isBn ? 'CSV এক্সপোর্ট' : 'Export CSV',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${allTrx.length}', style: TextStyle(fontSize: 12.5, color: mutedColor, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 20, color: mutedColor),
                  ],
                ),
                onTap: allTrx.isEmpty ? null : () => CsvExportService.exportAndShare(allTrx),
              ),
              _ThinDivider(borderColor),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.memory_rounded, size: 20, color: Color(0xFF12B76A)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${_telemetry?.batteryLevel ?? 100}% • ${_telemetry?.batteryTemperature.toStringAsFixed(0) ?? "28"}°C • RAM ${_telemetry?.freeRamMb ?? 0} MB',
                        style: TextStyle(fontSize: 12.5, color: mutedColor, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: _loadState,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(Icons.refresh_rounded, size: 18, color: mutedColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── 5. About & Update ────────────────────────────────────────────
          _SettingsGroupCard(
            color: cardColor,
            borderColor: borderColor,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D6FF2).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.bolt_rounded, color: Color(0xFF1D6FF2), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('EasyPay Agent', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                          Text('v${AppConfig.appVersion} • easypay-bd.vercel.app', style: TextStyle(fontSize: 12, color: mutedColor)),
                        ],
                      ),
                    ),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        UpdateService.checkForUpdates(
                          context,
                          serverUrl: agentState.serverUrl,
                          showNoUpdateToast: true,
                        );
                      },
                      child: Text(isBn ? 'আপডেট' : 'Update', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String text;
  const _GroupTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final List<Widget> children;

  const _SettingsGroupCard({
    required this.color,
    required this.borderColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _ThinDivider extends StatelessWidget {
  final Color color;
  const _ThinDivider(this.color);

  @override
  Widget build(BuildContext context) => Divider(height: 1, thickness: 0.8, indent: 46, color: color);
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  const _ActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: onTap == null ? Colors.grey : null,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _CompactChannelRow extends StatelessWidget {
  final String name;
  final Color color;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _CompactChannelRow({
    required this.name,
    required this.color,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                name[0],
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          Switch.adaptive(
            value: value,
            activeColor: color,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool active;
  final String activeLabel;
  final String inactiveLabel;

  const _StatusPill({
    required this.active,
    required this.activeLabel,
    required this.inactiveLabel,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? const Color(0xFF12B76A).withValues(alpha: 0.15) : const Color(0xFFF04438).withValues(alpha: 0.15);
    final fg = active ? const Color(0xFF12B76A) : const Color(0xFFF04438);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        active ? activeLabel : inactiveLabel,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
