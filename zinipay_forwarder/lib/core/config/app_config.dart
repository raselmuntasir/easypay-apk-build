class AppConfig {
  static const String appName = 'EasyPay Agent';
  static const String appTagline = 'Secure Payment Forwarder';
  static const String appVersion = '1.4.5';
  static const String developerName = 'Rasel';
  static const String developerWebsite = 'https://easypay-bd.vercel.app';
  static const String privacyPolicyUrl = 'https://easypay-bd.vercel.app/privacy';

  // Default server URLs
  static const String defaultEmulatorBackendUrl = 'http://10.0.2.2:5050';
  static const String defaultLocalhostBackendUrl = 'http://localhost:5050';
  static const String defaultProductionBackendUrl = 'https://easypay-bd.vercel.app';

  // RT-06: Strict HTTPS domain allowlists for backend pairing and APK auto-updates
  static const List<String> allowedBackendHosts = [
    'easypay-bd.vercel.app',
  ];
  static const List<String> allowedUpdateHosts = [
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'easypay-bd.vercel.app',
  ];

  static bool isTrustedBackendUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme != 'https') return false;
    return allowedBackendHosts.contains(uri.host.toLowerCase());
  }

  static bool isTrustedUpdateUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    if (!allowedUpdateHosts.contains(host)) return false;
    // AUD-012: Scope github.com strictly to the official EasyPay release repository path
    if (host == 'github.com') {
      return uri.path.startsWith('/raselmuntasir/easypay-apk-build/releases/download/') &&
          uri.path.toLowerCase().endsWith('.apk') &&
          !uri.path.contains('..');
    }
    if (host == 'easypay-bd.vercel.app') {
      return uri.path.startsWith('/downloads/') &&
          uri.path.toLowerCase().endsWith('.apk') &&
          !uri.path.contains('..');
    }
    return true;
  }

  // Backend Endpoints
  static const String ingestEndpoint = '/api/v1/device/sms/ingest';
  static const String heartbeatEndpoint = '/api/v1/device/heartbeat';
  static const String legacySyncEndpoint = '/api/v1/device/sync';
  static const String appVersionEndpoint = '/api/v1/app/version';

  // Retry Schedule (seconds)
  static const List<int> retryIntervalsSeconds = [5, 15, 30, 60, 120];
  static const int maxRetryAttempts = 5;

  // RT-16: Telephony Method & Event Channels aligned identically with MainActivity.kt
  static const String methodChannelName = 'com.zinipay.forwarder/telephony';
  static const String smsEventChannelName = 'com.zinipay.forwarder/sms_stream';
  static const String notificationEventChannelName = 'com.zinipay.forwarder/notification_stream';
}
