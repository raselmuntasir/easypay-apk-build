import '../core/storage/local_vault.dart';
import '../features/sms/services/mfs_sms_parser.dart';
import 'telephony_channel_service.dart';
import 'offline_queue_service.dart';

typedef NotificationCallback = void Function(Map<String, dynamic> data);

class NotificationListenerService {
  final TelephonyChannelService _channelService;
  final OfflineQueueService _queueService;

  NotificationListenerService({
    TelephonyChannelService? channelService,
    OfflineQueueService? queueService,
    LocalVault? vault,
  })  : _channelService = channelService ?? TelephonyChannelService(),
        _queueService = queueService ??
            (vault != null
                ? OfflineQueueService(vault: vault)
                : throw ArgumentError('NotificationListenerService requires either queueService or vault'));

  Future<bool> isPermissionGranted() async {
    return await _channelService.isNotificationListenerEnabled();
  }

  Future<void> requestPermission() async {
    await _channelService.openNotificationListenerSettings();
  }

  void startListening({NotificationCallback? onNotification}) {
    _channelService.startListeningNotifications((data) async {
      onNotification?.call(data);

      final provider = data['provider']?.toString() ?? 'MFS';
      final body = data['body']?.toString() ?? '';
      final title = data['title']?.toString() ?? '';

      // AUD-021 & RT2-03: Parse strictly through MfsSmsParser to drop OTPs/debits/promos before enqueuing;
      // never announce Soundbox prior to authoritative backend HTTP 201 confirmation.
      final fullText = '$title: $body';
      final parsed = MfsSmsParser.parse(provider, fullText);
      if (!parsed.success || parsed.amount == null || parsed.trxId == null) {
        return;
      }

      await _queueService.enqueueSms(
        rawSms: fullText,
        sender: provider,
        simSlot: 0,
        carrier: 'AppNotification',
        source: 'APP_NOTIFICATION',
      );
    });
  }

  void stopListening() {
    _channelService.stopListeningNotifications();
  }
}
