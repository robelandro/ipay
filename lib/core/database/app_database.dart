import 'dart:async';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/transactions/domain/parsed_transaction.dart';

class StoredTransaction {
  const StoredTransaction({
    required this.id,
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

  final int id;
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

  factory StoredTransaction.fromMap(Map<String, Object?> row) {
    return StoredTransaction(
      id: row['id']! as int,
      sourceKey: row['source_key']! as String,
      provider: row['provider']! as String,
      sender: row['sender']! as String,
      amountMinor: row['amount_minor']! as int,
      currency: row['currency']! as String,
      direction: TransactionDirection.values.byName(
        row['direction']! as String,
      ),
      receivedAtMillis: row['received_at_millis']! as int,
      reference: row['reference'] as String?,
      subscriptionId: row['subscription_id'] as int?,
      sessionId: row['session_id'] as String?,
    );
  }
}

class DailySummary {
  const DailySummary({required this.totalMinor, required this.count});

  final int totalMinor;
  final int count;
}

class LiveSessionRecord {
  const LiveSessionRecord({
    required this.id,
    required this.startedAtMillis,
    required this.transactionCount,
    required this.incomingTotalMinor,
    required this.outgoingTotalMinor,
    this.endedAtMillis,
  });

  final String id;
  final int startedAtMillis;
  final int? endedAtMillis;
  final int transactionCount;
  final int incomingTotalMinor;
  final int outgoingTotalMinor;

  factory LiveSessionRecord.fromMap(Map<String, Object?> row) {
    return LiveSessionRecord(
      id: row['session_id']! as String,
      startedAtMillis: row['started_at_millis']! as int,
      endedAtMillis: row['ended_at_millis'] as int?,
      transactionCount: row['transaction_count']! as int,
      incomingTotalMinor: row['incoming_total_minor']! as int,
      outgoingTotalMinor: row['outgoing_total_minor']! as int,
    );
  }
}

class AppDatabase {
  AppDatabase._(this._database);

  final Database _database;
  final _changes = StreamController<void>.broadcast();

  static Future<AppDatabase> open() async {
    final path = p.join(await getDatabasesPath(), 'ipay_local.db');
    final database = await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            source_key TEXT NOT NULL UNIQUE,
            provider TEXT NOT NULL,
            sender TEXT NOT NULL,
            amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
            currency TEXT NOT NULL,
            direction TEXT NOT NULL CHECK (direction IN ('incoming', 'outgoing')),
            received_at_millis INTEGER NOT NULL,
            reference TEXT,
            subscription_id INTEGER,
            session_id TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE live_sessions (
            id TEXT PRIMARY KEY,
            started_at_millis INTEGER NOT NULL,
            ended_at_millis INTEGER
          )
        ''');
        await db.execute(
          'CREATE INDEX transactions_received_at_idx '
          'ON transactions(received_at_millis DESC)',
        );
        await db.execute(
          'CREATE INDEX transactions_session_idx '
          'ON transactions(session_id, received_at_millis DESC)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE live_sessions (
              id TEXT PRIMARY KEY,
              started_at_millis INTEGER NOT NULL,
              ended_at_millis INTEGER
            )
          ''');
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN session_id TEXT',
          );
          await db.execute(
            'CREATE INDEX transactions_session_idx '
            'ON transactions(session_id, received_at_millis DESC)',
          );
        }
      },
    );
    return AppDatabase._(database);
  }

  Future<bool> insert(
    ParsedTransaction transaction, {
    bool notify = true,
  }) async {
    final insertedId = await _database.insert('transactions', {
      'source_key': transaction.sourceKey,
      'provider': transaction.provider,
      'sender': transaction.sender,
      'amount_minor': transaction.amountMinor,
      'currency': transaction.currency,
      'direction': transaction.direction.name,
      'received_at_millis': transaction.receivedAtMillis,
      'reference': transaction.reference,
      'subscription_id': transaction.subscriptionId,
      'session_id': transaction.sessionId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final inserted = insertedId != 0;
    if (inserted && notify) _changes.add(null);
    return inserted;
  }

  Future<List<bool>> insertMany(List<ParsedTransaction> transactions) async {
    if (transactions.isEmpty) return <bool>[];

    late List<Object?> results;
    await _database.transaction((transaction) async {
      final batch = transaction.batch();
      for (final item in transactions) {
        batch.insert('transactions', {
          'source_key': item.sourceKey,
          'provider': item.provider,
          'sender': item.sender,
          'amount_minor': item.amountMinor,
          'currency': item.currency,
          'direction': item.direction.name,
          'received_at_millis': item.receivedAtMillis,
          'reference': item.reference,
          'subscription_id': item.subscriptionId,
          'session_id': item.sessionId,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      results = await batch.commit(noResult: false);
    });

    final inserted = List<bool>.generate(
      transactions.length,
      (index) => results[index] is int && (results[index] as int) > 0,
      growable: false,
    );
    if (inserted.any((wasInserted) => wasInserted)) _changes.add(null);
    return inserted;
  }

  Future<String?> activeSessionId() async {
    final rows = await _database.query(
      'live_sessions',
      columns: ['id'],
      where: 'ended_at_millis IS NULL',
      orderBy: 'started_at_millis DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['id']! as String;
  }

  Future<String> startNewSession() async {
    final startedAt = DateTime.now().millisecondsSinceEpoch;
    final randomPart = Random.secure().nextInt(0x7fffffff).toRadixString(16);
    final sessionId = '$startedAt-$randomPart';

    await _database.transaction((transaction) async {
      await transaction.update('live_sessions', {
        'ended_at_millis': startedAt,
      }, where: 'ended_at_millis IS NULL');
      await transaction.insert('live_sessions', {
        'id': sessionId,
        'started_at_millis': startedAt,
        'ended_at_millis': null,
      });
    });
    _changes.add(null);
    return sessionId;
  }

  Future<List<StoredTransaction>> getTransactions({
    int limit = 100,
    String? sessionId,
  }) async {
    final rows = await _database.query(
      'transactions',
      where: sessionId == null ? null : 'session_id = ?',
      whereArgs: sessionId == null ? null : [sessionId],
      orderBy: 'received_at_millis DESC, id DESC',
      limit: limit,
    );
    return rows.map(StoredTransaction.fromMap).toList(growable: false);
  }

  Future<List<LiveSessionRecord>> getSessions({int limit = 100}) async {
    final rows = await _database.rawQuery(
      '''
      SELECT
        s.id AS session_id,
        s.started_at_millis,
        s.ended_at_millis,
        COUNT(t.id) AS transaction_count,
        COALESCE(SUM(CASE WHEN t.direction = 'incoming' THEN t.amount_minor ELSE 0 END), 0)
          AS incoming_total_minor,
        COALESCE(SUM(CASE WHEN t.direction = 'outgoing' THEN t.amount_minor ELSE 0 END), 0)
          AS outgoing_total_minor
      FROM live_sessions AS s
      LEFT JOIN transactions AS t ON t.session_id = s.id
      GROUP BY s.id
      ORDER BY s.started_at_millis DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(LiveSessionRecord.fromMap).toList(growable: false);
  }

  Future<List<StoredTransaction>> getSessionTransactions(
    String sessionId, {
    int limit = 1000,
  }) {
    return getTransactions(limit: limit, sessionId: sessionId);
  }

  Future<DailySummary> dailySummarySince(int startMillis) async {
    final result = await _database.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_minor), 0) AS total, COUNT(*) AS count
      FROM transactions
      WHERE direction = 'incoming' AND received_at_millis >= ?
      ''',
      [startMillis],
    );
    return DailySummary(
      totalMinor: (result.single['total'] as int?) ?? 0,
      count: (result.single['count'] as int?) ?? 0,
    );
  }

  Stream<DailySummary> watchDailySummary(int startMillis) async* {
    yield await dailySummarySince(startMillis);
    await for (final _ in _changes.stream) {
      yield await dailySummarySince(startMillis);
    }
  }

  Stream<List<StoredTransaction>> watchLiveTransactions() async* {
    Future<List<StoredTransaction>> loadActiveSession() async {
      final sessionId = await activeSessionId();
      if (sessionId == null) return const [];
      return getTransactions(sessionId: sessionId);
    }

    yield await loadActiveSession();
    await for (final _ in _changes.stream) {
      yield await loadActiveSession();
    }
  }

  Stream<List<StoredTransaction>> watchTransactions() async* {
    yield await getTransactions();
    await for (final _ in _changes.stream) {
      yield await getTransactions();
    }
  }

  Future<void> close() async {
    await _changes.close();
    await _database.close();
  }
}
