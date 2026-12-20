import 'incoming_sms.dart';

class InboxScanResult {
  const InboxScanResult({required this.messages, required this.truncated});

  final List<IncomingSms> messages;
  final bool truncated;
}
