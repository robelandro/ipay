import '../../../core/database/app_database.dart';
import '../../../core/models/incoming_sms.dart';
import '../domain/parsed_transaction.dart';
import '../domain/transaction_parser.dart';

enum IngestDisposition { unsupported, inserted, duplicate }

class TransactionIngestResult {
  const TransactionIngestResult({required this.disposition, this.transaction});

  final IngestDisposition disposition;
  final ParsedTransaction? transaction;
}

class TransactionRepository {
  TransactionRepository(this._database, this._parser);

  final AppDatabase _database;
  final TransactionParser _parser;

  Stream<List<StoredTransaction>> watchTransactions() =>
      _database.watchLiveTransactions();

  Future<String?> activeSessionId() => _database.activeSessionId();

  Future<String> startNewSession() => _database.startNewSession();

  Future<TransactionIngestResult> ingestLive(
    IncomingSms sms, {
    Set<String>? enabledProviderIds,
    Set<String> enabledDirections = const {'incoming'},
    Map<String, Set<String>>? providerDirections,
  }) async {
    final sessionId =
        await _database.activeSessionId() ?? await _database.startNewSession();
    return _ingest(
      sms,
      enabledProviderIds: enabledProviderIds,
      enabledDirections: enabledDirections,
      providerDirections: providerDirections,
      sessionId: sessionId,
      notify: true,
    );
  }

  Future<TransactionIngestResult> analyzeHistorical(
    IncomingSms sms, {
    required Set<String> enabledProviderIds,
    required Set<String> enabledDirections,
    Map<String, Set<String>>? providerDirections,
  }) {
    return _ingest(
      sms,
      enabledProviderIds: enabledProviderIds,
      enabledDirections: enabledDirections,
      providerDirections: providerDirections,
      sessionId: null,
      notify: false,
    );
  }

  Future<List<TransactionIngestResult>> analyzeHistoricalBatch(
    List<IncomingSms> messages, {
    required Set<String> enabledProviderIds,
    required Set<String> enabledDirections,
    Map<String, Set<String>>? providerDirections,
  }) async {
    final parsed = <ParsedTransaction>[];
    final sourceIndexes = <int>[];
    final outcomes = List<TransactionIngestResult>.filled(
      messages.length,
      const TransactionIngestResult(disposition: IngestDisposition.unsupported),
    );

    for (var index = 0; index < messages.length; index++) {
      final transaction = _parser.parse(
        messages[index],
        enabledProviderIds: enabledProviderIds,
        enabledDirections: enabledDirections,
        providerDirections: providerDirections,
        sessionId: null,
      );
      if (transaction == null) continue;
      parsed.add(transaction);
      sourceIndexes.add(index);
    }

    final inserted = await _database.insertMany(parsed);
    for (var index = 0; index < parsed.length; index++) {
      outcomes[sourceIndexes[index]] = TransactionIngestResult(
        disposition: inserted[index]
            ? IngestDisposition.inserted
            : IngestDisposition.duplicate,
        transaction: parsed[index],
      );
    }
    return outcomes;
  }

  Future<TransactionIngestResult> _ingest(
    IncomingSms sms, {
    required Set<String>? enabledProviderIds,
    required Set<String> enabledDirections,
    required Map<String, Set<String>>? providerDirections,
    required String? sessionId,
    required bool notify,
  }) async {
    final transaction = _parser.parse(
      sms,
      enabledProviderIds: enabledProviderIds,
      enabledDirections: enabledDirections,
      providerDirections: providerDirections,
      sessionId: sessionId,
    );
    if (transaction == null) {
      return const TransactionIngestResult(
        disposition: IngestDisposition.unsupported,
      );
    }

    final inserted = await _database.insert(transaction, notify: notify);
    return TransactionIngestResult(
      disposition: inserted
          ? IngestDisposition.inserted
          : IngestDisposition.duplicate,
      transaction: transaction,
    );
  }
}
