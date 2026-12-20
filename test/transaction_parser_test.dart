import 'package:flutter_test/flutter_test.dart';
import 'package:ipay/core/models/incoming_sms.dart';
import 'package:ipay/features/transactions/domain/parsed_transaction.dart';
import 'package:ipay/features/transactions/domain/transaction_parser.dart';

void main() {
  late TransactionParser parser;

  setUp(() => parser = TransactionParser());

  test('parses a CBE credited SMS as incoming ETB', () {
    final transaction = parser.parse(
      _sms(
        sender: 'CBE',
        body:
            'Your Account was credited with ETB 1,250.50. Current Balance is ETB 4,000.',
      ),
    );

    expect(transaction, isNotNull);
    expect(transaction!.provider, 'CBE');
    expect(transaction.direction, TransactionDirection.incoming);
    expect(transaction.amountMinor, 125050);
    expect(transaction.currency, 'ETB');
  });

  test('parses CBE debited SMS even without space after ETB', () {
    final transaction = parser.parse(
      _sms(
        sender: 'CBE',
        body:
            'Dear Customer your Account ****1234 has been debited with ETB1,500.00.',
      ),
      providerDirections: {
        'cbe': {'outgoing'},
      },
    );

    expect(transaction, isNotNull);
    expect(transaction!.direction, TransactionDirection.outgoing);
    expect(transaction.amountMinor, 150000);
  });

  test('incoming is the default and outgoing needs explicit opt-in', () {
    final sms = _sms(
      sender: 'CBE',
      body: 'Your account has been debited with ETB 50.00.',
    );

    expect(parser.parse(sms), isNull);
    expect(
      parser.parse(sms, enabledDirections: {'outgoing'})?.direction,
      TransactionDirection.outgoing,
    );
  });

  test('respects per-provider direction settings independently', () {
    final cbeOut = _sms(
      sender: 'CBE',
      body: 'Your account has been debited with ETB 50.00.',
    );
    final telebirrOut = _sms(
      sender: '127',
      body: 'Dear Customer You have transferred ETB 20.00 to 251900000000.',
    );
    final settings = {
      'cbe': {'incoming'},
      'telebirr': {'incoming', 'outgoing'},
    };

    expect(parser.parse(cbeOut, providerDirections: settings), isNull);
    final parsed = parser.parse(telebirrOut, providerDirections: settings);
    expect(parsed, isNotNull);
    expect(parsed!.provider, 'telebirr');
    expect(parsed.direction, TransactionDirection.outgoing);
    expect(parsed.amountMinor, 2000);
  });

  test('parses CBEBirr credited and ATM withdrawn Br. formats', () {
    final incoming = parser.parse(
      _sms(
        sender: 'CBEBirr',
        body:
            'Dear Customer, your CBE Birr account has been credited with 1,000.00Br. on 20/12/26, Txn ID ABC12345.',
      ),
    );
    expect(incoming, isNotNull);
    expect(incoming!.direction, TransactionDirection.incoming);
    expect(incoming.amountMinor, 100000);
    expect(incoming.reference, 'ABC12345');

    final outgoing = parser.parse(
      _sms(
        sender: 'CBEBirr',
        body:
            'Dear Customer, you have withdrawn 500.00Br. from CBE ATM on 20/12/26, Txn ID DEF67890.',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(outgoing, isNotNull);
    expect(outgoing!.direction, TransactionDirection.outgoing);
    expect(outgoing.amountMinor, 50000);

    // Voucher message must be ignored.
    expect(
      parser.parse(
        _sms(
          sender: 'CBEBirr',
          body:
              'Dear Customer, as per your request for CBE Birr ATM cash out voucher, Amount 500.00Br.',
        ),
        enabledDirections: {'incoming', 'outgoing'},
      ),
      isNull,
    );
  });

  test('parses Awash Bank incoming reversal and outgoing transfers', () {
    final incoming = parser.parse(
      _sms(
        sender: 'Awash Bank',
        body:
            'Dear Customer, your Account 01320xxxxxx1000 has been Credited with ETB 250.00 on 20/12/26.',
      ),
    );
    expect(incoming, isNotNull);
    expect(incoming!.direction, TransactionDirection.incoming);
    expect(incoming.amountMinor, 25000);

    final transfer = parser.parse(
      _sms(
        sender: 'Awash Bank',
        body:
            'Dear Customer , You have transferred to other bank ETB 125.00 To 123456789 In ZamZam Bank S.C.',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(transfer, isNotNull);
    expect(transfer!.direction, TransactionDirection.outgoing);
    expect(transfer.amountMinor, 12500);

    final payment = parser.parse(
      _sms(
        sender: 'Awash Bank',
        body:
            'Dear Customer , Your payment of 10 ETB to AIA PLC has been successful.',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(payment, isNotNull);
    expect(payment!.amountMinor, 1000);

    // Request to pay is not a completed transfer.
    expect(
      parser.parse(
        _sms(
          sender: 'Awash Bank',
          body:
              'Dear Customer, your Request to Pay for ETB 10 from USER at Dashen Bank has been sent successfully.',
        ),
        enabledDirections: {'outgoing'},
      ),
      isNull,
    );
  });

  test('parses ZamZam credited and debited formats', () {
    final incoming = parser.parse(
      _sms(
        sender: 'ZamZam Bank',
        body:
            'Dear Customer, your account ****1234 has been credited with ETB 750.25.',
      ),
    );
    expect(incoming, isNotNull);
    expect(incoming!.direction, TransactionDirection.incoming);
    expect(incoming.amountMinor, 75025);

    final outgoingWith = parser.parse(
      _sms(
        sender: 'ZamZam Bank',
        body:
            'Your account has been successfully debited with ETB 300.00 service charge.',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(outgoingWith, isNotNull);
    expect(outgoingWith!.amountMinor, 30000);

    final outgoingIs = parser.parse(
      _sms(
        sender: 'ZamZam Bank',
        body: 'Dear Customer ETB 95.50 is debited from your ****1234.',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(outgoingIs, isNotNull);
    expect(outgoingIs!.amountMinor, 9550);
  });

  test('parses telebirr from 127 and telebirr senders', () {
    final receivedEn = parser.parse(
      _sms(
        sender: '127',
        body:
            'Dear Customer, You have received ETB 450.00 by transaction number TX123456 from ZamZam Bank SC.',
      ),
    );
    expect(receivedEn, isNotNull);
    expect(receivedEn!.provider, 'telebirr');
    expect(receivedEn.direction, TransactionDirection.incoming);
    expect(receivedEn.amountMinor, 45000);
    expect(receivedEn.reference, 'TX123456');

    final sentAm = parser.parse(
      _sms(
        sender: '127',
        body: 'ውድ ደንበኛ ወደ Example(2519****0000) 20.00 ብር በ 20/12/2026 ልከዋል።',
      ),
      enabledDirections: {'outgoing'},
    );
    expect(sentAm, isNotNull);
    expect(sentAm!.provider, 'telebirr');
    expect(sentAm.direction, TransactionDirection.outgoing);
    expect(sentAm.amountMinor, 2000);

    final receivedAm = parser.parse(
      _sms(sender: 'telebirr', body: '... ተቀብለዋል 125.50 ብር ...'),
    );
    expect(receivedAm, isNotNull);
    expect(receivedAm!.provider, 'telebirr');
    expect(receivedAm.direction, TransactionDirection.incoming);
    expect(receivedAm.amountMinor, 12550);

    // ATM withdrawal secret code must be ignored.
    expect(
      parser.parse(
        _sms(
          sender: '127',
          body:
              'Dear Customer, Your ATM withdrawal secret code is 123456 for an amount of ETB 500.00.',
        ),
        enabledDirections: {'incoming', 'outgoing'},
      ),
      isNull,
    );
  });

  test('parses M-PESA transactions and ignores failed/promo SMS', () {
    final sent = parser.parse(
      _sms(sender: 'MPESA Info', body: '... ወጪ 35 ብር ...'),
      enabledDirections: {'outgoing'},
    );
    expect(sent, isNotNull);
    expect(sent!.provider, 'M-PESA');
    expect(sent.direction, TransactionDirection.outgoing);
    expect(sent.amountMinor, 3500);

    final received = parser.parse(
      _sms(
        sender: 'MPESA',
        body: 'Dear Customer, you have received 120.00 Birr from BANK.',
      ),
    );
    expect(received, isNotNull);
    expect(received!.direction, TransactionDirection.incoming);
    expect(received.amountMinor, 12000);

    // Failed transaction must be ignored.
    expect(
      parser.parse(
        _sms(sender: 'MPESA', body: 'አልተሳካም። 500.00 ብር ለመክፈል በቂ ገንዘብ የለዎትም።'),
        enabledDirections: {'incoming', 'outgoing'},
      ),
      isNull,
    );

    // Promo SMS must be ignored.
    expect(
      parser.parse(
        _sms(
          sender: 'MPESA Info',
          body:
              "Don't miss out! Do as little as 10 Birr and get a bonus. Dial *777#.",
        ),
        enabledDirections: {'incoming', 'outgoing'},
      ),
      isNull,
    );
  });

  test('parses Bank of Abyssinia credit alert', () {
    final transaction = parser.parse(
      _sms(sender: 'BOA', body: 'Your account was credited with ETB 1,000.'),
    );

    expect(transaction, isNotNull);
    expect(transaction!.provider, 'Bank of Abyssinia');
    expect(transaction.direction, TransactionDirection.incoming);
    expect(transaction.amountMinor, 100000);
  });

  test('does not guess direction when localized SMS is ambiguous', () {
    expect(
      parser.parse(_sms(sender: 'telebirr', body: '... 120 ብር ...')),
      isNull,
    );
    expect(
      parser.parse(
        _sms(sender: 'telebirr', body: '... received 120 ብር ...'),
        enabledProviderIds: {'cbe'},
      ),
      isNull,
    );
  });

  test('ignores unknown provider, OTP, and unrecognized format', () {
    expect(
      parser.parse(_sms(sender: 'Unknown Bank', body: 'ETB 500 received')),
      isNull,
    );
    expect(
      parser.parse(_sms(sender: 'CBE', body: 'Your one-time code is 500')),
      isNull,
    );
    expect(
      parser.parse(
        _sms(
          sender: 'BOA',
          body: 'Dear Customer, Use OTP 123456 to verify your account.',
        ),
      ),
      isNull,
    );
  });
}

IncomingSms _sms({required String sender, required String body}) {
  return IncomingSms(
    key: 'test-key',
    sender: sender,
    body: body,
    receivedAtMillis: DateTime(2026, 12, 20, 10).millisecondsSinceEpoch,
    subscriptionId: 0,
  );
}
