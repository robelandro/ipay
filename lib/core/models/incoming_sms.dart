class IncomingSms {
  const IncomingSms({
    required this.key,
    required this.sender,
    required this.body,
    required this.receivedAtMillis,
    this.subscriptionId,
  });

  final String key;
  final String sender;
  final String body;
  final int receivedAtMillis;
  final int? subscriptionId;

  factory IncomingSms.fromPlatformMap(Map<Object?, Object?> map) {
    return IncomingSms(
      key: map['key'] as String,
      sender: map['sender'] as String,
      body: map['body'] as String,
      receivedAtMillis: (map['receivedAtMillis'] as num).toInt(),
      subscriptionId: (map['subscriptionId'] as num?)?.toInt(),
    );
  }
}
