import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../security/security_utils.dart';

class LocalVault {
  static const MethodChannel _bgChannel = MethodChannel(AppConfig.methodChannelName);

  static Future<void> _syncNativeBackgroundVault(String token, String backendUrl) async {
    try {
      await _bgChannel.invokeMethod('syncBackgroundCredentials', {
        'token': token,
        'backendUrl': backendUrl,
      });
    } catch (_) {}
  }
  static const String _keyDeviceId = 'zp_device_id';
  static const String _keyDeviceToken = 'zp_device_token';
  static const String _keyDeviceName = 'zp_device_name';
  static const String _keyAndroidVersion = 'zp_android_version';
  static const String _keyMerchantId = 'zp_merchant_id';
  static const String _keyMerchantName = 'zp_merchant_name';
  static const String _keyBackendUrl = 'zp_backend_url';
  static const String _keyLanguage = 'zp_language';
  static const String _keyThemeMode = 'zp_theme_mode';
  static const String _keyProviderBkash = 'zp_prov_bkash';
  static const String _keyProviderNagad = 'zp_prov_nagad';
  static const String _keyProviderRocket = 'zp_prov_rocket';
  static const String _keyProviderUpay = 'zp_prov_upay';
  static const String _keyOfflineQueue = 'zp_offline_queue';
  static const String _keyHistoryTransactions = 'zp_history_transactions';
  static const String _keyActivityLogs = 'zp_activity_logs';
  static const String _keyAutoSync = 'zp_auto_sync';

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;

  // In-memory hydrated cache for encrypted secrets & sensitive SMS queues
  String _cachedDeviceToken;
  String _cachedOfflineQueueJson;
  String _cachedHistoryJson;

  LocalVault(
    this._prefs,
    this._secureStorage, {
    String deviceToken = '',
    String offlineQueueJson = '',
    String historyJson = '',
  })  : _cachedDeviceToken = deviceToken,
        _cachedOfflineQueueJson = offlineQueueJson,
        _cachedHistoryJson = historyJson;

  /// RT2-08: Uses Android Keystore-backed EncryptedSharedPreferences for sensitive
  /// device tokens & SMS payloads, and transparently migrates + purges legacy plaintext prefs.
  static Future<LocalVault> init({FlutterSecureStorage? secureStorage}) async {
    final prefs = await SharedPreferences.getInstance();
    final secure = secureStorage ??
        const FlutterSecureStorage(
          aOptions: AndroidOptions(encryptedSharedPreferences: true),
        );

    String token = (await secure.read(key: _keyDeviceToken)) ?? '';
    final legacyToken = prefs.getString(_keyDeviceToken);
    if (legacyToken != null && legacyToken.isNotEmpty) {
      if (token.isEmpty) {
        token = legacyToken;
        await secure.write(key: _keyDeviceToken, value: token);
      }
      await prefs.remove(_keyDeviceToken);
    }

    String queueJson = (await secure.read(key: _keyOfflineQueue)) ?? '';
    final legacyQueue = prefs.getString(_keyOfflineQueue);
    if (legacyQueue != null && legacyQueue.isNotEmpty) {
      if (queueJson.isEmpty) {
        queueJson = legacyQueue;
        await secure.write(key: _keyOfflineQueue, value: queueJson);
      }
      await prefs.remove(_keyOfflineQueue);
    }

    String historyJson = (await secure.read(key: _keyHistoryTransactions)) ?? '';
    final legacyHistory = prefs.getString(_keyHistoryTransactions);
    if (legacyHistory != null && legacyHistory.isNotEmpty) {
      if (historyJson.isEmpty) {
        historyJson = legacyHistory;
        await secure.write(key: _keyHistoryTransactions, value: historyJson);
      }
      await prefs.remove(_keyHistoryTransactions);
    }

    // Enforce trusted backend URL even for previously stored configs
    final storedUrl = prefs.getString(_keyBackendUrl);
    if (storedUrl != null && !AppConfig.isTrustedBackendUrl(storedUrl)) {
      await prefs.setString(_keyBackendUrl, AppConfig.defaultProductionBackendUrl);
    }

    final effectiveUrl = (storedUrl != null && AppConfig.isTrustedBackendUrl(storedUrl))
        ? storedUrl
        : AppConfig.defaultProductionBackendUrl;
    if (token.isNotEmpty) {
      await _syncNativeBackgroundVault(token, effectiveUrl);
    }

    return LocalVault(
      prefs,
      secure,
      deviceToken: token,
      offlineQueueJson: queueJson,
      historyJson: historyJson,
    );
  }

  // Device & Merchant Pairing
  String get deviceId {
    var id = _prefs.getString(_keyDeviceId);
    if (id == null || id.isEmpty) {
      id = SecurityUtils.generateDeviceId();
      _prefs.setString(_keyDeviceId, id);
    }
    return id;
  }

  Future<void> setDeviceId(String id) => _prefs.setString(_keyDeviceId, id);

  String get deviceName => _prefs.getString(_keyDeviceName) ?? '';
  Future<void> setDeviceName(String name) => _prefs.setString(_keyDeviceName, name);

  String get androidVersion => _prefs.getString(_keyAndroidVersion) ?? '';
  Future<void> setAndroidVersion(String v) => _prefs.setString(_keyAndroidVersion, v);

  String get deviceToken => _cachedDeviceToken;
  Future<void> setDeviceToken(String token) async {
    _cachedDeviceToken = token.trim();
    await _secureStorage.write(key: _keyDeviceToken, value: _cachedDeviceToken);
    await _prefs.remove(_keyDeviceToken);
    await _syncNativeBackgroundVault(_cachedDeviceToken, backendUrl);
  }

  String get merchantId => _prefs.getString(_keyMerchantId) ?? '';
  Future<void> setMerchantId(String id) => _prefs.setString(_keyMerchantId, id);

  String get merchantName => _prefs.getString(_keyMerchantName) ?? '';
  Future<void> setMerchantName(String name) => _prefs.setString(_keyMerchantName, name);

  String get backendUrl {
    final stored = _prefs.getString(_keyBackendUrl) ?? AppConfig.defaultProductionBackendUrl;
    return AppConfig.isTrustedBackendUrl(stored) ? stored : AppConfig.defaultProductionBackendUrl;
  }

  Future<void> setBackendUrl(String url) async {
    final trimmed = url.trim();
    if (!AppConfig.isTrustedBackendUrl(trimmed)) {
      throw ArgumentError('Untrusted or non-HTTPS backend URL rejected');
    }
    await _prefs.setString(_keyBackendUrl, trimmed);
  }

  bool get isPaired => _cachedDeviceToken.isNotEmpty;

  // Localization & Theme
  String get language => _prefs.getString(_keyLanguage) ?? 'bn'; // Default Bangla
  Future<void> setLanguage(String code) => _prefs.setString(_keyLanguage, code);

  String get themeMode => _prefs.getString(_keyThemeMode) ?? 'light'; // dark, light, system
  Future<void> setThemeMode(String mode) => _prefs.setString(_keyThemeMode, mode);

  // MFS Provider Toggles
  bool get bkashEnabled => _prefs.getBool(_keyProviderBkash) ?? true;
  Future<void> setBkashEnabled(bool enabled) => _prefs.setBool(_keyProviderBkash, enabled);

  bool get nagadEnabled => _prefs.getBool(_keyProviderNagad) ?? true;
  Future<void> setNagadEnabled(bool enabled) => _prefs.setBool(_keyProviderNagad, enabled);

  bool get rocketEnabled => _prefs.getBool(_keyProviderRocket) ?? true;
  Future<void> setRocketEnabled(bool enabled) => _prefs.setBool(_keyProviderRocket, enabled);

  bool get upayEnabled => _prefs.getBool(_keyProviderUpay) ?? true;
  Future<void> setUpayEnabled(bool enabled) => _prefs.setBool(_keyProviderUpay, enabled);

  bool get autoSync => _prefs.getBool(_keyAutoSync) ?? true;
  Future<void> setAutoSync(bool enabled) => _prefs.setBool(_keyAutoSync, enabled);

  // Offline Queue (Encrypted JSON List)
  List<Map<String, dynamic>> getOfflineQueue() {
    if (_cachedOfflineQueueJson.isEmpty) return [];
    try {
      final decoded = jsonDecode(_cachedOfflineQueueJson) as List;
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOfflineQueue(List<Map<String, dynamic>> items) async {
    _cachedOfflineQueueJson = jsonEncode(items);
    await _secureStorage.write(key: _keyOfflineQueue, value: _cachedOfflineQueueJson);
    await _prefs.remove(_keyOfflineQueue);
  }

  // Synced Transactions (Encrypted JSON List with PII masking on raw SMS)
  List<Map<String, dynamic>> getTransactionHistory() {
    if (_cachedHistoryJson.isEmpty) return [];
    try {
      final decoded = jsonDecode(_cachedHistoryJson) as List;
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTransactionHistory(List<Map<String, dynamic>> items) async {
    final trimmed = items.length > 200 ? items.sublist(0, 200) : items;
    final sanitized = trimmed.map((item) {
      final copy = Map<String, dynamic>.from(item);
      // AUD-021: Fix raw_sms key typo (SmsTransaction.toJson emits 'raw_sms') & mask sender phone
      if (copy['raw_sms'] is String) {
        copy['raw_sms'] = SecurityUtils.sanitizeRawSms(copy['raw_sms'] as String);
      }
      if (copy['rawSms'] is String) {
        copy['rawSms'] = SecurityUtils.sanitizeRawSms(copy['rawSms'] as String);
      }
      if (copy['sender'] is String && (copy['sender'] as String).isNotEmpty) {
        copy['sender'] = SecurityUtils.maskPhoneNumber(copy['sender'] as String);
      }
      return copy;
    }).toList();
    _cachedHistoryJson = jsonEncode(sanitized);
    await _secureStorage.write(key: _keyHistoryTransactions, value: _cachedHistoryJson);
    await _prefs.remove(_keyHistoryTransactions);
  }

  // Sanitized Activity Logs
  List<Map<String, dynamic>> getActivityLogs() {
    final raw = _prefs.getString(_keyActivityLogs);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addLog(String action, String details) async {
    final logs = getActivityLogs();
    logs.insert(0, {
      'timestamp': DateTime.now().toIso8601String(),
      'action': action,
      'details': SecurityUtils.sanitizeRawSms(details),
    });
    final trimmed = logs.length > 150 ? logs.sublist(0, 150) : logs;
    await _prefs.setString(_keyActivityLogs, jsonEncode(trimmed));
  }

  Future<void> clearLogs() async {
    await _prefs.remove(_keyActivityLogs);
  }

  /// Disconnect device completely wipes encrypted credentials, queues, history, logs & stops native service (AUD-021)
  Future<void> disconnectDevice() async {
    _cachedDeviceToken = '';
    _cachedOfflineQueueJson = '';
    _cachedHistoryJson = '';
    await _secureStorage.delete(key: _keyDeviceToken);
    await _secureStorage.delete(key: _keyOfflineQueue);
    await _secureStorage.delete(key: _keyHistoryTransactions);
    await _prefs.remove(_keyDeviceToken);
    await _prefs.remove(_keyMerchantId);
    await _prefs.remove(_keyMerchantName);
    await _prefs.remove(_keyOfflineQueue);
    await _prefs.remove(_keyHistoryTransactions);
    await _prefs.remove(_keyActivityLogs);
    await _syncNativeBackgroundVault('', backendUrl);
    try {
      await _bgChannel.invokeMethod('stopForegroundService');
    } catch (_) {}
  }
}
