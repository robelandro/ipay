class SupportedProvider {
  const SupportedProvider({
    required this.id,
    required this.name,
    required this.senderIds,
  });

  final String id;
  final String name;
  final List<String> senderIds;
}

const supportedProviders = <SupportedProvider>[
  SupportedProvider(
    id: 'cbe',
    name: 'Commercial Bank of Ethiopia',
    senderIds: ['CBE'],
  ),
  SupportedProvider(id: 'cbe_birr', name: 'CBE Birr', senderIds: ['CBEBirr']),
  SupportedProvider(id: 'awash', name: 'Awash Bank', senderIds: ['Awash Bank']),
  SupportedProvider(
    id: 'zamzam',
    name: 'ZamZam Bank',
    senderIds: ['ZamZam Bank'],
  ),
  SupportedProvider(
    id: 'telebirr',
    name: 'telebirr',
    senderIds: ['telebirr', '127'],
  ),
  SupportedProvider(
    id: 'mpesa',
    name: 'M-PESA',
    senderIds: [
      'MPESA',
      'M-PESA',
      'MPESA Info',
      'M-PESA Info',
      'Mpesa Info',
      'Safaricom',
      'SAFARICOM',
    ],
  ),
  SupportedProvider(
    id: 'boa',
    name: 'Bank of Abyssinia',
    senderIds: [
      'BOA',
      'Bank of Abyssinia',
      'Abyssinia Bank',
      'Abissiniya Bank',
    ],
  ),
];

SupportedProvider? providerForId(String id) {
  for (final provider in supportedProviders) {
    if (provider.id == id) return provider;
  }
  return null;
}

SupportedProvider? providerForSender(String sender) {
  final normalized = sender.trim().toLowerCase();
  for (final provider in supportedProviders) {
    if (provider.senderIds.any((id) => id.toLowerCase() == normalized)) {
      return provider;
    }
  }
  return null;
}

String? providerIdForSender(String sender) => providerForSender(sender)?.id;
