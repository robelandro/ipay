import '../../../core/models/incoming_sms.dart';
import '../../../core/sms/supported_provider.dart';
import 'parsed_transaction.dart';

/// Parses only formats verified against real SMS examples.
/// Unknown, failed, promotional, OTP, and voucher messages are ignored.
class TransactionParser {
  static final _amountPattern = RegExp(r'([0-9][0-9,]*(?:\.[0-9]{1,2})?)');
  static final _currencyAmountPattern = RegExp(
    r'(?:ETB|BIRR|BR\.?|ብር)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)|([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*(?:ETB|BIRR|BR\.?|ብር)',
    caseSensitive: false,
  );

  static const _ignoredPhrases = [
    'one-time password',
    'otp',
    'activation code',
    'wrong pin',
    'pin is locked',
    'pin or password is incorrect',
    'security credential',
    'atm cash out voucher',
    'withdrawal secret code',
    'የሚስጥር ቁጥርዎ',
    'የቫውቸር ቁጥር',
    'request to pay',
    'lottery ticket',
    'አልተሳካም',
    'insufficient',
    'unsuccessful',
    'special offer',
    "don't miss out",
    'bonus airtime',
    'dial *',
    'top-up',
  ];

  ParsedTransaction? parse(
    IncomingSms sms, {
    Set<String>? enabledProviderIds,
    Set<String>? enabledDirections,
    Map<String, Set<String>>? providerDirections,
    String? sessionId,
  }) {
    final sender = sms.sender.trim();
    final providerId = providerIdForSender(sender);
    if (providerId == null) return null;

    final Set<String> directions;
    if (providerDirections != null) {
      directions = providerDirections[providerId] ?? const <String>{};
      if (directions.isEmpty) return null;
    } else {
      if (enabledProviderIds != null &&
          !enabledProviderIds.contains(providerId)) {
        return null;
      }
      directions = enabledDirections ?? const {'incoming'};
      if (directions.isEmpty) return null;
    }

    final body = sms.body.replaceAll('\u00a0', ' ').trim();
    final normalizedBody = body.toLowerCase();
    if (_ignoredPhrases.any(normalizedBody.contains)) return null;

    final providerName = providerForId(providerId)?.name ?? sender;

    if (providerId == 'cbe') {
      return _parseCbe(sms, body, sender, directions, sessionId);
    }

    if (providerId == 'cbe_birr') {
      return _parseCbeBirr(sms, body, sender, directions, sessionId);
    }

    if (providerId == 'awash') {
      return _parseAwash(
        sms,
        body,
        normalizedBody,
        providerName,
        directions,
        sessionId,
      );
    }

    if (providerId == 'zamzam') {
      return _parseZamZam(sms, body, providerName, directions, sessionId);
    }

    if (providerId == 'telebirr') {
      return _parseTelebirr(
        sms,
        body,
        normalizedBody,
        providerName,
        directions,
        sessionId,
      );
    }

    if (providerId == 'mpesa' || providerId == 'boa') {
      final direction = _directionForLocalizedMessage(normalizedBody);
      final amount = _currencyAmountPattern.firstMatch(body);
      if (direction == null || amount == null) return null;
      return _transaction(
        sms,
        provider: providerName,
        amountText: amount.group(1) ?? amount.group(2)!,
        direction: direction,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    return null;
  }

  ParsedTransaction? _parseCbe(
    IncomingSms sms,
    String body,
    String provider,
    Set<String> directions,
    String? sessionId,
  ) {
    final credited = RegExp(
      r'credited\s+with\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (credited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: credited.group(1)!,
        direction: TransactionDirection.incoming,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final debited = RegExp(
      r'debited\s+with\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (debited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: debited.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    return null;
  }

  ParsedTransaction? _parseCbeBirr(
    IncomingSms sms,
    String body,
    String provider,
    Set<String> directions,
    String? sessionId,
  ) {
    final credited = RegExp(
      r'credited\s+with\s+(?:etb\s*)?' +
          _amountPattern.pattern +
          r'(?:\s*br\.?|\s*etb)?',
      caseSensitive: false,
    ).firstMatch(body);
    if (credited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: credited.group(1)!,
        direction: TransactionDirection.incoming,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final debited = RegExp(
      r'(?:debited\s+with\s+etb\s*|withdrawn\s+)' +
          _amountPattern.pattern +
          r'(?:\s*br\.?|\s*etb)?',
      caseSensitive: false,
    ).firstMatch(body);
    if (debited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: debited.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    return null;
  }

  ParsedTransaction? _parseAwash(
    IncomingSms sms,
    String body,
    String normalizedBody,
    String provider,
    Set<String> directions,
    String? sessionId,
  ) {
    final credited = RegExp(
      r'credited\s+with\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (credited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: credited.group(1)!,
        direction: TransactionDirection.incoming,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final transferred = RegExp(
      r'transferred\s+to\s+other\s+bank\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (transferred != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: transferred.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final payment = RegExp(
      r'your\s+payment\s+of\s+' +
          _amountPattern.pattern +
          r'\s*etb\b.*has\s+been\s+successful',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(body);
    if (payment != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: payment.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final sent = RegExp(
      r'you\s+have\s+sent\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (sent != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: sent.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    if (normalizedBody.contains('sent successfully')) {
      final amount = RegExp(
        r'for\s+etb\s*' + _amountPattern.pattern,
        caseSensitive: false,
      ).firstMatch(body);
      if (amount != null) {
        return _transaction(
          sms,
          provider: provider,
          amountText: amount.group(1)!,
          direction: TransactionDirection.outgoing,
          reference: _reference(body),
          sessionId: sessionId,
          enabledDirections: directions,
        );
      }
    }

    return null;
  }

  ParsedTransaction? _parseZamZam(
    IncomingSms sms,
    String body,
    String provider,
    Set<String> directions,
    String? sessionId,
  ) {
    final credited = RegExp(
      r'credited\s+with\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (credited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: credited.group(1)!,
        direction: TransactionDirection.incoming,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final debitedWith = RegExp(
      r'debited\s+with\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (debitedWith != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: debitedWith.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final amountDebited = RegExp(
      r'etb\s*' + _amountPattern.pattern + r'\s+is\s+debited\s+from',
      caseSensitive: false,
    ).firstMatch(body);
    if (amountDebited != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: amountDebited.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    return null;
  }

  ParsedTransaction? _parseTelebirr(
    IncomingSms sms,
    String body,
    String normalizedBody,
    String provider,
    Set<String> directions,
    String? sessionId,
  ) {
    final receivedEn = RegExp(
      r'you\s+have\s+received\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (receivedEn != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: receivedEn.group(1)!,
        direction: TransactionDirection.incoming,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final transferredEn = RegExp(
      r'you\s+have\s+transferred\s+etb\s*' + _amountPattern.pattern,
      caseSensitive: false,
    ).firstMatch(body);
    if (transferredEn != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: transferredEn.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final withdrawCompletedEn = RegExp(
      r'request\s+to\s+withdraw\s+etb\s*' +
          _amountPattern.pattern +
          r'.*is\s+successfully\s+completed',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(body);
    if (withdrawCompletedEn != null) {
      return _transaction(
        sms,
        provider: provider,
        amountText: withdrawCompletedEn.group(1)!,
        direction: TransactionDirection.outgoing,
        reference: _reference(body),
        sessionId: sessionId,
        enabledDirections: directions,
      );
    }

    final direction = _directionForLocalizedMessage(normalizedBody);
    final amount = _currencyAmountPattern.firstMatch(body);
    if (direction == null || amount == null) return null;
    return _transaction(
      sms,
      provider: provider,
      amountText: amount.group(1) ?? amount.group(2)!,
      direction: direction,
      reference: _reference(body),
      sessionId: sessionId,
      enabledDirections: directions,
    );
  }

  TransactionDirection? _directionForLocalizedMessage(String body) {
    const incomingCues = [
      'received',
      'credited',
      'deposit',
      'ተቀብለዋል',
      'ተቀብሏል',
      'ገቢ',
      'ደረሷል',
      'ገብቷል',
    ];
    const outgoingCues = [
      'sent',
      'debited',
      'paid',
      'transferred',
      'bought',
      'withdraw',
      'ወጪ',
      'ተልኳል',
      'ልከዋል',
      'ተላከ',
      'አስተላልፏል',
      'አስተላልፈዋል',
      'ተከፍሏል',
      'ከፍለዋል',
      'ገዝተዋል',
    ];
    final isIncoming = incomingCues.any(body.contains);
    final isOutgoing = outgoingCues.any(body.contains);
    if (isIncoming == isOutgoing) return null;
    return isIncoming
        ? TransactionDirection.incoming
        : TransactionDirection.outgoing;
  }

  ParsedTransaction? _transaction(
    IncomingSms sms, {
    required String provider,
    required String amountText,
    required TransactionDirection direction,
    String? reference,
    String? sessionId,
    required Set<String> enabledDirections,
  }) {
    if (!enabledDirections.contains(direction.name)) return null;
    final amount = _parseEtbMinorUnits(amountText);
    if (amount == null || amount <= 0) return null;

    return ParsedTransaction(
      sourceKey: sms.key,
      provider: provider,
      sender: sms.sender,
      amountMinor: amount,
      currency: 'ETB',
      direction: direction,
      receivedAtMillis: sms.receivedAtMillis,
      reference: reference,
      subscriptionId: sms.subscriptionId,
      sessionId: sessionId,
    );
  }

  int? _parseEtbMinorUnits(String raw) {
    final normalized = raw.replaceAll(',', '');
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final whole = int.tryParse(parts.first);
    if (whole == null) return null;
    final fractional = parts.length == 1
        ? 0
        : int.parse(parts.last.padRight(2, '0'));
    return whole * 100 + fractional;
  }

  String? _reference(String body) {
    final match = RegExp(
      r'\b(?:ref(?:erence)?|txn\s*id|transaction\s+(?:number|id))(?:\s*(?:no\.?|number|is))?\s*[:#-]?\s*([A-Z0-9-]{5,})',
      caseSensitive: false,
    ).firstMatch(body);
    return match?.group(1);
  }
}
