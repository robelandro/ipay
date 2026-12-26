import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipay/app/app.dart';
import 'package:ipay/app/providers.dart';
import 'package:ipay/core/database/app_database.dart';
import 'package:ipay/core/l10n/app_localizations.dart';
import 'package:ipay/core/models/inbox_scan_result.dart';
import 'package:ipay/core/models/incoming_sms.dart';
import 'package:ipay/core/platform/sms_bridge.dart';
import 'package:ipay/features/settings/presentation/settings_screen.dart';
import 'package:ipay/features/transactions/data/transaction_repository.dart';
import 'package:ipay/features/transactions/domain/parsed_transaction.dart';

void main() {
  testWidgets('live display fits portrait and landscape layouts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smsBridgeProvider.overrideWithValue(_FakeSmsBridge()),
          transactionRepositoryProvider.overrideWithValue(_FakeRepository()),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(const <StoredTransaction>[]),
          ),
          dailySummaryProvider.overrideWith(
            (ref, startMillis) =>
                Stream.value(const DailySummary(totalMinor: 0, count: 0)),
          ),
        ],
        child: const IpayApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Live transactions'), findsOneWidget);
    expect(find.text('Ready for the next payment'), findsOneWidget);
    expect(find.text('Start live display'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(400, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('paused session controls fit a narrow portrait screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smsBridgeProvider.overrideWithValue(_FakeSmsBridge()),
          transactionRepositoryProvider.overrideWithValue(
            _FakeRepository(hasSession: true),
          ),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(const <StoredTransaction>[]),
          ),
          dailySummaryProvider.overrideWith(
            (ref, startMillis) =>
                Stream.value(const DailySummary(totalMinor: 0, count: 0)),
          ),
        ],
        child: const IpayApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Resume live'), findsOneWidget);
    expect(find.text('New session'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings renders per-provider direction table with bulk actions',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [smsBridgeProvider.overrideWithValue(_FakeSmsBridge())],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Enable all'), findsOneWidget);
      expect(find.text('Disable all'), findsOneWidget);
      expect(find.text('In'), findsOneWidget);
      expect(find.text('Out'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('telebirr'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('telebirr'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('M-PESA'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('M-PESA'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Bank of Abyssinia'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Bank of Abyssinia'), findsOneWidget);
      expect(find.byKey(const ValueKey('incoming_cbe')), findsOneWidget);
      expect(find.byKey(const ValueKey('outgoing_cbe')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('settings supports payment sound toggle and Amharic language', (
    tester,
  ) async {
    final bridge = _FakeSmsBridge();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [smsBridgeProvider.overrideWithValue(bridge)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: ref.watch(appLocaleProvider),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const SettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Payment voice alert is disabled by default and reveals "Test voice" when enabled.
    expect(find.text('Read payment aloud'), findsOneWidget);
    expect(find.text('Test voice'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('payment_sound_switch')));
    await tester.pumpAndSettle();
    expect(bridge.paymentSound, isTrue);
    expect(find.text('Test voice'), findsOneWidget);

    // Switching to Amharic immediately translates the UI.
    await tester.tap(find.text('አማርኛ'));
    await tester.pumpAndSettle();
    expect(find.text('ቅንብሮች'), findsOneWidget);
    expect(find.text('የክፍያ ድምፅ ማንበብ'), findsOneWidget);
    expect(bridge.language, 'am');
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus mode shows session received amount and payment count', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final tx1 = StoredTransaction(
      id: 2,
      sourceKey: 'focus-fixture-1',
      provider: 'M-PESA',
      sender: 'MPESA',
      amountMinor: 24000,
      currency: 'ETB',
      direction: TransactionDirection.incoming,
      receivedAtMillis: DateTime(2026, 12, 20, 10).millisecondsSinceEpoch,
      sessionId: 'focus-session',
    );
    final tx2 = StoredTransaction(
      id: 3,
      sourceKey: 'focus-fixture-2',
      provider: 'telebirr',
      sender: '127',
      amountMinor: 10000,
      currency: 'ETB',
      direction: TransactionDirection.incoming,
      receivedAtMillis: DateTime(2026, 12, 20, 10, 5).millisecondsSinceEpoch,
      sessionId: 'focus-session',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smsBridgeProvider.overrideWithValue(_FakeSmsBridge(focusMode: true)),
          transactionRepositoryProvider.overrideWithValue(
            _FakeRepository(hasSession: true),
          ),
          transactionsProvider.overrideWith((ref) => Stream.value([tx1, tx2])),
          dailySummaryProvider.overrideWith(
            (ref, startMillis) =>
                Stream.value(const DailySummary(totalMinor: 99000, count: 9)),
          ),
        ],
        child: const IpayApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PAYMENT RECEIVED'), findsOneWidget);
    expect(find.text('Session received'), findsOneWidget);
    expect(find.text('ETB 340.00'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Received today'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('listening button shows Pause and Resume labels', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smsBridgeProvider.overrideWithValue(
            _FakeSmsBridge(hasReceive: true, listening: true),
          ),
          transactionRepositoryProvider.overrideWithValue(
            _FakeRepository(hasSession: true),
          ),
          transactionsProvider.overrideWith(
            (ref) => Stream.value(const <StoredTransaction>[]),
          ),
          dailySummaryProvider.overrideWith(
            (ref, startMillis) =>
                Stream.value(const DailySummary(totalMinor: 0, count: 0)),
          ),
        ],
        child: const IpayApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Pause animation'), findsNothing);
    expect(
      find.text('Background battery restrictions are disabled.'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Pause'));
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Resume animation'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(
      find.text('Background battery restrictions are disabled.'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('transaction slide fits a short landscape screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transaction = StoredTransaction(
      id: 1,
      sourceKey: 'fixture-key',
      provider: 'CBE',
      sender: 'CBE',
      amountMinor: 125050,
      currency: 'ETB',
      direction: TransactionDirection.incoming,
      receivedAtMillis: DateTime(2026, 12, 20, 10).millisecondsSinceEpoch,
      sessionId: 'fixture-session',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smsBridgeProvider.overrideWithValue(_FakeSmsBridge()),
          transactionRepositoryProvider.overrideWithValue(_FakeRepository()),
          transactionsProvider.overrideWith(
            (ref) => Stream.value([transaction]),
          ),
          dailySummaryProvider.overrideWith(
            (ref, startMillis) =>
                Stream.value(const DailySummary(totalMinor: 125050, count: 1)),
          ),
        ],
        child: const IpayApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PAYMENT RECEIVED'), findsOneWidget);
    expect(find.textContaining('1,250.50'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}

class _FakeSmsBridge extends SmsBridge {
  _FakeSmsBridge({
    this.focusMode = false,
    this.hasReceive = false,
    this.listening = false,
  });

  final bool focusMode;
  final bool hasReceive;
  final bool listening;
  bool paymentSound = false;
  String language = 'en';

  @override
  Stream<IncomingSms> get incomingMessages => const Stream.empty();

  @override
  Future<bool> hasReceivePermission() async => hasReceive;

  @override
  Future<bool> requestReceivePermission() async => hasReceive;

  @override
  Future<bool> hasReadPermission() async => false;

  @override
  Future<bool> requestReadPermission() async => false;

  @override
  Future<Set<String>> getEnabledProviderIds() async => {'cbe'};

  @override
  Future<void> setEnabledProviderIds(Set<String> ids) async {}

  @override
  Future<Set<String>> getEnabledDirections() async => {'incoming'};

  @override
  Future<void> setEnabledDirections(Set<String> directions) async {}

  @override
  Future<Map<String, Set<String>>> getProviderDirections() async => {
    'cbe': {'incoming'},
  };

  @override
  Future<void> setProviderDirections(
    Map<String, Set<String>> providerDirections,
  ) async {}

  @override
  Future<InboxScanResult> queryInbox({
    required int startMillis,
    required int endMillisExclusive,
    required Set<String> providerIds,
  }) async => const InboxScanResult(messages: [], truncated: false);

  @override
  Future<bool> isListeningEnabled() async => listening;

  @override
  Future<void> setListeningEnabled(bool enabled) async {}

  @override
  Future<void> setDisplayAwake(bool enabled) async {}

  @override
  Future<bool> isFocusModeEnabled() async => focusMode;

  @override
  Future<void> setFocusModeEnabled(bool enabled) async {}

  @override
  Future<bool> isSlideshowPaused() async => false;

  @override
  Future<void> setSlideshowPaused(bool paused) async {}

  @override
  Future<bool> isPaymentSoundEnabled() async => paymentSound;

  @override
  Future<void> setPaymentSoundEnabled(bool enabled) async {
    paymentSound = enabled;
  }

  @override
  Future<void> playPaymentSound() async {}

  @override
  Future<void> speakPayment(String text, {String languageCode = 'en'}) async {}

  @override
  Future<String> getAppLanguage() async => language;

  @override
  Future<void> setAppLanguage(String languageCode) async {
    language = languageCode;
  }

  @override
  Future<bool> isBatteryOptimizationIgnored() async => true;

  @override
  Future<bool> requestBatteryOptimizationExemption() async => true;

  @override
  Future<List<IncomingSms>> getPendingMessages() async => const [];

  @override
  Future<void> acknowledgeMessages(Iterable<String> keys) async {}
}

class _FakeRepository implements TransactionRepository {
  _FakeRepository({this.hasSession = false});

  final bool hasSession;

  @override
  Stream<List<StoredTransaction>> watchTransactions() =>
      Stream.value(const <StoredTransaction>[]);

  @override
  Future<String?> activeSessionId() async => hasSession ? 'test-session' : null;

  @override
  Future<String> startNewSession() async => 'test-session';

  @override
  Future<TransactionIngestResult> ingestLive(
    IncomingSms sms, {
    Set<String>? enabledProviderIds,
    Set<String> enabledDirections = const {'incoming'},
    Map<String, Set<String>>? providerDirections,
  }) async =>
      const TransactionIngestResult(disposition: IngestDisposition.unsupported);

  @override
  Future<TransactionIngestResult> analyzeHistorical(
    IncomingSms sms, {
    required Set<String> enabledProviderIds,
    required Set<String> enabledDirections,
    Map<String, Set<String>>? providerDirections,
  }) async =>
      const TransactionIngestResult(disposition: IngestDisposition.unsupported);

  @override
  Future<List<TransactionIngestResult>> analyzeHistoricalBatch(
    List<IncomingSms> messages, {
    required Set<String> enabledProviderIds,
    required Set<String> enabledDirections,
    Map<String, Set<String>>? providerDirections,
  }) async => List.filled(
    messages.length,
    const TransactionIngestResult(disposition: IngestDisposition.unsupported),
  );
}
