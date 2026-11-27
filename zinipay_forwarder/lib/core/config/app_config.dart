class AppConfig {
  static const String appName = 'EasyPay Agent';
  static const String appTagline = 'Secure Payment Forwarder';
  static const String appVersion = '1.2.0';
  static const String developerName = 'Rasel';
  static const String developerWebsite = 'https://easypay-bd.vercel.app';
  static const String privacyPolicyUrl = 'https://easypay-bd.vercel.app/privacy';

  // Default server URLs
  static const String defaultEmulatorBackendUrl = 'http://10.0.2.2:5050';
  static const String defaultLocalhostBackendUrl = 'http://localhost:5050';
  static const String defaultProductionBackendUrl = 'https://easypay-bd.vercel.app';

  // Backend Endpoints
  static const String ingestEndpoint = '/api/v1/device/sms/ingest';
  static const String heartbeatEndpoint = '/api/v1/device/heartbeat';
  static const String legacySyncEndpoint = '/api/v1/device/sync';
  static const String appVersionEndpoint = '/api/v1/app/version';

  // Retry Schedule (seconds)
  static const List<int> retryIntervalsSeconds = [5, 15, 30, 60, 120];
  static const int maxRetryAttempts = 5;

  // Telephony Method & Event Channels
  static const String methodChannelName = 'com.EasyPay.forwarder/telephony';
  static const String smsEventChannelName = 'com.EasyPay.forwarder/sms_stream';
  static const String notificationEventChannelName = 'com.EasyPay.forwarder/notification_stream';
}
