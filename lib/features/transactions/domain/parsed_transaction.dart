enum TransactionDirection { incoming, outgoing }

class ParsedTransaction {
  const ParsedTransaction({
    required this.sourceKey,
    required this.provider,
    required this.sender,
    required this.amountMinor,
    required this.currency,
    required this.direction,
    required this.receivedAtMillis,
    this.reference,
    this.subscriptionId,
    this.sessionId,
  });

  final String sourceKey;
  final String provider;
  final String sender;
  final int amountMinor;
  final String currency;
  final TransactionDirection direction;
  final int receivedAtMillis;
  final String? reference;
  final int? subscriptionId;
  final String? sessionId;
}
