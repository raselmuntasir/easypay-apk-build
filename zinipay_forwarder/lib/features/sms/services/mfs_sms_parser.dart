import '../../../../core/security/security_utils.dart';
import '../models/sms_transaction.dart';

class ParsedMfsResult {
  final bool success;
  final String provider; // 'bKash','Nagad','Rocket','Upay','DBBL','BRAC','IslamiBank','CityBank','UNKNOWN'
  final String? trxId;
  final double? amount;
  final String? sender;
  final double? balance;
  final String rawText;
  final String? error;

  const ParsedMfsResult({
    required this.success,
    required this.provider,
    this.trxId,
    this.amount,
    this.sender,
    this.balance,
    required this.rawText,
    this.error,
  });

  SmsTransaction toTransaction({int? simSlot, String? carrier, String? source = 'SMS', String? smsOrigin}) {
    final cleanTrx    = (trxId ?? '').toUpperCase();
    final cleanAmount = amount ?? 0.0;
    final fingerprint = SecurityUtils.generateFingerprint(provider, cleanTrx, cleanAmount);
    return SmsTransaction(
      id:         'trx_${DateTime.now().millisecondsSinceEpoch}_$cleanTrx',
      provider:   provider,
      trxId:      cleanTrx,
      amount:     cleanAmount,
      sender:     sender ?? '',
      rawSms:     rawText,
      receivedAt: DateTime.now(),
      status:     SmsStatus.received,
      fingerprint: fingerprint,
      simSlot:    simSlot,
      carrier:    carrier,
      source:     source,
      smsOrigin:  (smsOrigin != null && smsOrigin.trim().isNotEmpty) ? smsOrigin.trim() : provider,
    );
  }

  /// Human-friendly provider colour
  static int colorFor(String provider) {
    switch (provider) {
      case 'bKash':      return 0xFFE2136E;
      case 'Nagad':      return 0xFFF7941D;
      case 'Rocket':     return 0xFF8C3494;
      case 'Upay':       return 0xFF00A3E0;
      case 'DBBL':       return 0xFF005BAC;
      case 'BRAC':       return 0xFFE31837;
      case 'IslamiBank': return 0xFF006400;
      case 'CityBank':   return 0xFF003087;
      default:           return 0xFF6B7280;
    }
  }
}

class MfsSmsParser {
  // RT2-03: Reject outgoing / debit SMS across all providers so Send Money / Cash Out
  // is NEVER credited or announced by the soundbox as an incoming payment.
  // Note: Do not block "uddokta:" globally since legitimate Nagad Cash In Received includes "Uddokta:".
  static final _globalOutgoingDebit = RegExp(
    r'\b(?:send\s+money|cash\s*out|sent\s+(?:tk|bdt)|paid\s+(?:tk|bdt)|payment\s+successful|payment\s+of\s+(?:tk|bdt)|mobile\s*recharge|bill\s*pay|debited|debit\s+alert|withdrawn|receiver:|purchase\s+of)\b',
    caseSensitive: false,
  );

  static final _globalOtp = RegExp(
    r'\b(?:one[\s-]?time\s+password|verification\s+code|security\s+code|do\s+not\s+share|your\s+(?:bkash|nagad|rocket|upay)?\s*(?:otp|pin))\b',
    caseSensitive: false,
  );

  // Strict Official Sender-ID Allowlists (mirrored 1:1 with backend src/parsers/mfs.parser.ts)
  static const Map<String, List<String>> _allowedSenders = {
    'bKash': ['BKASH', '16247'],
    'Nagad': ['NAGAD', '16167'],
    'Rocket': ['ROCKET', '16216'],
    'Upay': ['UPAY', '16268'],
    'DBBL': ['DBBL', 'DUTCHBANGLA'],
    'BRAC': ['BRACBANK', 'BRAC'],
    'IslamiBank': ['IBBL', 'ISLAMIBANK'],
    'CityBank': ['CITYBANK', 'CBTXN'],
  };

  // ── bKash ────────────────────────────────────────────────────────────────
  static final _bkashTrx    = RegExp(r'\bTrxID\s+([A-Z0-9][A-Z0-9_]{4,23})\b',       caseSensitive: false);
  static final _bkashAmount = RegExp(r'(?:received(?: payment)?|Cash In)\s+Tk\s+([\d,]+(?:\.\d+)?)', caseSensitive: false);
  static final _bkashCredit = RegExp(r'\b(?:you\s+have\s+received|received\s+payment|cash\s+in)\b', caseSensitive: false);
  static final _bkashSender = RegExp(r'from\s+(?:[A-Za-z.]+(?:\s+[A-Za-z.]+){0,3}\s+)?([0-9+*xX]{7,15})', caseSensitive: false);
  static final _bkashBal    = RegExp(r'Balance\s+Tk\s+([\d,]+(?:\.\d+)?)',           caseSensitive: false);

  // ── Nagad ────────────────────────────────────────────────────────────────
  static final _nagadTrx    = RegExp(r'\b(?:TxnID|TrxID):\s*([A-Z0-9][A-Z0-9_]{4,23})\b', caseSensitive: false);
  static final _nagadAmount = RegExp(r'(?:Received\s+Amount:?\s*Tk|Amount:?\s*Tk|received\s+Tk)\s*([\d,]+(?:\.\d+)?)', caseSensitive: false);
  static final _nagadCredit = RegExp(r'\b(?:money\s+received|received\s+amount|cash\s+in|payment\s+received|received\s+tk)\b', caseSensitive: false);
  static final _nagadSender = RegExp(r'(?:from|Sender:?|Customer:?|Uddokta:?)\s*([0-9+*xX]{7,15})', caseSensitive: false);
  static final _nagadBal    = RegExp(r'Balance:?\s*Tk\s*([\d,]+(?:\.\d+)?)',         caseSensitive: false);

  // ── Rocket ───────────────────────────────────────────────────────────────
  static final _rocketTrx    = RegExp(r'\b(?:TxnId|TrxID|Txn ID):\s*([A-Z0-9][A-Z0-9_]{4,23})\b', caseSensitive: false);
  static final _rocketAmount = RegExp(r'Tk\s*([\d,]+(?:\.\d+)?)\s*received',         caseSensitive: false);
  static final _rocketCredit = RegExp(r'\breceived\b',                               caseSensitive: false);
  static final _rocketSender = RegExp(r'from\s*([0-9+*xX]{7,15})',                   caseSensitive: false);

  // ── Upay ─────────────────────────────────────────────────────────────────
  static final _upayTrx1    = RegExp(r'\b(?:TrxID|TxnID|Txn ID):\s*([A-Z0-9][A-Z0-9_]{4,23})\b', caseSensitive: false);
  static final _upayTrx2    = RegExp(r'\b(?:TrxID|TxnID)\s+([A-Z0-9][A-Z0-9_]{4,23})\b',         caseSensitive: false);
  static final _upayAmount1 = RegExp(r'(?:received(?: payment)?|Cash In)\s+Tk\s+([\d,]+(?:\.\d+)?)', caseSensitive: false);
  static final _upayAmount2 = RegExp(r'Tk\s*([\d,]+(?:\.\d+)?)\s*received',          caseSensitive: false);
  static final _upayCredit  = RegExp(r'\b(?:received|cash\s+in)\b',                  caseSensitive: false);
  static final _upaySender  = RegExp(r'from\s+([0-9+*xX]{7,15})',                    caseSensitive: false);
  static final _upayBal     = RegExp(r'Balance\s+Tk\s+([\d,]+(?:\.\d+)?)',           caseSensitive: false);

  // ── Banks (BDT) ──────────────────────────────────────────────────────────
  static final _bankTrxPrimary  = RegExp(r'\b(?:TxnRef|TxnID|TrxID):\s*([A-Z0-9][A-Z0-9_-]{4,23})\b', caseSensitive: false);
  static final _bankTrxFallback = RegExp(r'\b(?:Ref|Ref No):\s*([A-Z0-9][A-Z0-9_-]{4,23})\b',         caseSensitive: false);
  static final _bankBDT         = RegExp(r'BDT\s*([\d,]+(?:\.\d+)?)',                                 caseSensitive: false);
  static final _bankCredit      = RegExp(r'\b(?:credited|credit\s+alert|credit:|deposited|received)\b', caseSensitive: false);
  static final _bankBal         = RegExp(r'(?:Bal|Avl Bal|Avail Bal|Available Bal|Balance):\s*BDT\s*([\d,]+(?:\.\d+)?)', caseSensitive: false);

  // ── Helpers ──────────────────────────────────────────────────────────────
  static double _num(String raw) => double.tryParse(raw.replaceAll(',', '')) ?? 0.0;
  static String? _clean(RegExpMatch? m) => m?.group(1)?.replaceAll(RegExp(r'^\+?88'), '');
  static String _normalizeSender(String sender) =>
      sender.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_]'), '');

  static String _stripCustomerRef(String raw) {
    final normalized = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    final refMatch = RegExp(r'\bRef:?\s', caseSensitive: false).firstMatch(normalized);
    if (refMatch == null) return normalized;
    final prefix = normalized.substring(0, refMatch.start).trim();
    final tail = normalized.substring(refMatch.start);
    final trailingBalRe = RegExp(r'\bBalance:?\s*Tk\s+[\d,]+(?:\.\d+)?\.?\s*$', caseSensitive: false);

    // AUD-030: If genuine TrxID/TxnID already appeared before Ref (e.g., Nagad TxnID ... Ref:),
    // never search inside customer-controlled Ref tail for TrxIDs.
    if (RegExp(r'\b(?:TrxID|TxnID|TxnId|Txn\s+ID)\s*:?\s*[A-Z0-9]{6,20}\b', caseSensitive: false).hasMatch(prefix)) {
      final trailingBal = trailingBalRe.firstMatch(tail);
      return trailingBal != null ? '$prefix ${trailingBal.group(0)!.trim()}'.trim() : prefix;
    }

    final trxMatches = RegExp(r'\b(?:TrxID|TxnID|TxnId|Txn\s+ID)\b', caseSensitive: false).allMatches(tail).toList();
    if (trxMatches.isEmpty) {
      final trailingBal = trailingBalRe.firstMatch(tail);
      return trailingBal != null ? '$prefix ${trailingBal.group(0)!.trim()}'.trim() : prefix;
    }
    int startKeep = trxMatches.last.start;
    final beforeTrx = tail.substring(0, startKeep);
    // Only preserve Balance if immediately adjacent to last TrxID (prevents Ref debit-word smuggling)
    final anchoredBal = trailingBalRe.firstMatch(beforeTrx);
    if (anchoredBal != null && anchoredBal.start > 0) {
      startKeep = anchoredBal.start;
    }
    return '$prefix ${tail.substring(startKeep).trim()}'.trim();
  }

  static RegExpMatch? _lastMatch(RegExp re, String text) {
    final all = re.allMatches(text).toList();
    return all.isNotEmpty ? all.last : null;
  }

  static bool isOfficialSender(String senderAddress) {
    final rawClean = senderAddress.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (rawClean.isEmpty || RegExp(r'^\+?\d{7,}$').hasMatch(rawClean)) {
      return false;
    }
    final normalized = _normalizeSender(senderAddress);
    for (final senders in _allowedSenders.values) {
      if (senders.contains(normalized)) return true;
    }
    return false;
  }

  static ParsedMfsResult? _rejectOutgoing(String provider, String text, String rawText) {
    if (_globalOtp.hasMatch(text)) {
      return ParsedMfsResult(
        success: false,
        provider: provider,
        rawText: rawText,
        error: 'OTP or verification $provider SMS rejected',
      );
    }
    if (_globalOutgoingDebit.hasMatch(text)) {
      return ParsedMfsResult(
        success: false,
        provider: provider,
        rawText: rawText,
        error: 'Outgoing or debit $provider SMS rejected',
      );
    }
    return null;
  }

  // ── MFS parsers ──────────────────────────────────────────────────────────
  static ParsedMfsResult parseBkash(String rawText) {
    final text = _stripCustomerRef(rawText);
    final debit = _rejectOutgoing('bKash', text, rawText);
    if (debit != null) return debit;
    if (!_bkashCredit.hasMatch(text)) {
      return ParsedMfsResult(success: false, provider: 'bKash', rawText: rawText, error: 'bKash SMS missing incoming credit confirmation');
    }
    final t = _lastMatch(_bkashTrx, text);
    final a = _bkashAmount.firstMatch(text);
    if (t != null && a != null) {
      final amount = _num(a.group(1)!);
      if (!amount.isFinite || amount <= 0) {
        return ParsedMfsResult(success: false, provider: 'bKash', rawText: rawText, error: 'Invalid bKash amount');
      }
      return ParsedMfsResult(
        success: true, provider: 'bKash',
        trxId:   t.group(1)!.toUpperCase(),
        amount:  amount,
        sender:  _clean(_bkashSender.firstMatch(text)),
        balance: _bkashBal.firstMatch(text) != null ? _num(_bkashBal.firstMatch(text)!.group(1)!) : null,
        rawText: rawText,
      );
    }
    return ParsedMfsResult(success: false, provider: 'bKash', rawText: rawText, error: 'Failed bKash parse');
  }

  static ParsedMfsResult parseNagad(String rawText) {
    final text = _stripCustomerRef(rawText);
    final debit = _rejectOutgoing('Nagad', text, rawText);
    if (debit != null) return debit;
    if (!_nagadCredit.hasMatch(text)) {
      return ParsedMfsResult(success: false, provider: 'Nagad', rawText: rawText, error: 'Nagad SMS missing incoming credit confirmation');
    }
    final t = _lastMatch(_nagadTrx, text);
    final a = _nagadAmount.firstMatch(text);
    if (t != null && a != null) {
      final amount = _num(a.group(1)!);
      if (!amount.isFinite || amount <= 0) {
        return ParsedMfsResult(success: false, provider: 'Nagad', rawText: rawText, error: 'Invalid Nagad amount');
      }
      return ParsedMfsResult(
        success: true, provider: 'Nagad',
        trxId:   t.group(1)!.toUpperCase(),
        amount:  amount,
        sender:  _clean(_nagadSender.firstMatch(text)),
        balance: _nagadBal.firstMatch(text) != null ? _num(_nagadBal.firstMatch(text)!.group(1)!) : null,
        rawText: rawText,
      );
    }
    return ParsedMfsResult(success: false, provider: 'Nagad', rawText: rawText, error: 'Failed Nagad parse');
  }

  static ParsedMfsResult parseRocket(String rawText) {
    final text = _stripCustomerRef(rawText);
    final debit = _rejectOutgoing('Rocket', text, rawText);
    if (debit != null) return debit;
    if (!_rocketCredit.hasMatch(text)) {
      return ParsedMfsResult(success: false, provider: 'Rocket', rawText: rawText, error: 'Rocket SMS missing incoming credit confirmation');
    }
    final t = _lastMatch(_rocketTrx, text);
    final a = _rocketAmount.firstMatch(text);
    if (t != null && a != null) {
      final amount = _num(a.group(1)!);
      if (!amount.isFinite || amount <= 0) {
        return ParsedMfsResult(success: false, provider: 'Rocket', rawText: rawText, error: 'Invalid Rocket amount');
      }
      return ParsedMfsResult(
        success: true, provider: 'Rocket',
        trxId:  t.group(1)!.toUpperCase(),
        amount: amount,
        sender: _clean(_rocketSender.firstMatch(text)),
        rawText: rawText,
      );
    }
    return ParsedMfsResult(success: false, provider: 'Rocket', rawText: rawText, error: 'Failed Rocket parse');
  }

  static ParsedMfsResult parseUpay(String rawText) {
    final text = _stripCustomerRef(rawText);
    final debit = _rejectOutgoing('Upay', text, rawText);
    if (debit != null) return debit;
    if (!_upayCredit.hasMatch(text)) {
      return ParsedMfsResult(success: false, provider: 'Upay', rawText: rawText, error: 'Upay SMS missing incoming credit confirmation');
    }
    final t = _lastMatch(_upayTrx1, text) ?? _lastMatch(_upayTrx2, text);
    final a = _upayAmount1.firstMatch(text) ?? _upayAmount2.firstMatch(text);
    if (t != null && a != null) {
      final amount = _num(a.group(1)!);
      if (!amount.isFinite || amount <= 0) {
        return ParsedMfsResult(success: false, provider: 'Upay', rawText: rawText, error: 'Invalid Upay amount');
      }
      return ParsedMfsResult(
        success: true, provider: 'Upay',
        trxId:   t.group(1)!.toUpperCase(),
        amount:  amount,
        sender:  _clean(_upaySender.firstMatch(text)),
        balance: _upayBal.firstMatch(text) != null ? _num(_upayBal.firstMatch(text)!.group(1)!) : null,
        rawText: rawText,
      );
    }
    return ParsedMfsResult(success: false, provider: 'Upay', rawText: rawText, error: 'Failed Upay parse');
  }

  // ── Bank parsers ─────────────────────────────────────────────────────────
  static ParsedMfsResult _parseBank(String rawText, String provider) {
    final text = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
    final debit = _rejectOutgoing(provider, text, rawText);
    if (debit != null) return debit;
    if (!_bankCredit.hasMatch(text)) {
      return ParsedMfsResult(success: false, provider: provider, rawText: rawText, error: '$provider SMS missing incoming credit confirmation');
    }
    final t = _lastMatch(_bankTrxPrimary, text) ?? _lastMatch(_bankTrxFallback, text);
    final allBdt = _bankBDT.allMatches(text).toList();
    final bal    = _bankBal.firstMatch(text);
    double? amount;
    if (allBdt.isNotEmpty) {
      for (final m in allBdt) {
        final v = _num(m.group(1)!);
        if (bal == null || v != _num(bal.group(1)!)) { amount = v; break; }
      }
      amount ??= _num(allBdt.first.group(1)!);
    }
    if (t != null && amount != null && amount.isFinite && amount > 0) {
      return ParsedMfsResult(
        success: true, provider: provider,
        trxId:   t.group(1)!.toUpperCase(),
        amount:  amount,
        balance: bal != null ? _num(bal.group(1)!) : null,
        rawText: rawText,
      );
    }
    return ParsedMfsResult(success: false, provider: provider, rawText: rawText, error: 'Failed $provider parse');
  }

  static ParsedMfsResult parseDBBL(String text)       => _parseBank(text, 'DBBL');
  static ParsedMfsResult parseBRAC(String text)        => _parseBank(text, 'BRAC');
  static ParsedMfsResult parseIslamiBank(String text)  => _parseBank(text, 'IslamiBank');
  static ParsedMfsResult parseCityBank(String text)    => _parseBank(text, 'CityBank');

  // ── Universal entrypoint (RT2-03 Strict Anti-Spoofing Allowlist) ─────────
  static ParsedMfsResult parse(String senderAddress, String body) {
    if (senderAddress.length > 64 || body.isEmpty || body.length > 2000) {
      return ParsedMfsResult(
        success: false,
        provider: 'UNKNOWN',
        rawText: body.length > 2000 ? body.substring(0, 2000) : body,
        error: 'SMS sender or body exceeds allowed length limits',
      );
    }
    // Reject empty senders and personal/foreign phone numbers (7+ digits)
    final rawClean = senderAddress.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (rawClean.isEmpty || RegExp(r'^\+?\d{7,}$').hasMatch(rawClean)) {
      return ParsedMfsResult(
        success: false,
        provider: 'UNKNOWN',
        rawText: body,
        error: 'Spoofed SMS rejected: phone number or empty sender cannot be an official MFS/Bank sender',
      );
    }

    final normalizedSender = _normalizeSender(senderAddress);

    if (_allowedSenders['bKash']!.contains(normalizedSender))      return parseBkash(body);
    if (_allowedSenders['Nagad']!.contains(normalizedSender))      return parseNagad(body);
    if (_allowedSenders['Rocket']!.contains(normalizedSender))     return parseRocket(body);
    if (_allowedSenders['Upay']!.contains(normalizedSender))       return parseUpay(body);
    if (_allowedSenders['DBBL']!.contains(normalizedSender))       return parseDBBL(body);
    if (_allowedSenders['BRAC']!.contains(normalizedSender))       return parseBRAC(body);
    if (_allowedSenders['IslamiBank']!.contains(normalizedSender)) return parseIslamiBank(body);
    if (_allowedSenders['CityBank']!.contains(normalizedSender))   return parseCityBank(body);

    // NO body-keyword fallback: spoofed or unrecognized sender IDs are strictly rejected
    return ParsedMfsResult(
      success: false,
      provider: 'UNKNOWN',
      rawText: body,
      error: 'Spoofed or unrecognized MFS/Bank sender ID rejected',
    );
  }
}
