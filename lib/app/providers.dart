import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/platform/sms_bridge.dart';
import '../features/transactions/data/transaction_repository.dart';
import '../features/transactions/domain/transaction_parser.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('AppDatabase must be provided at startup');
});

final smsBridgeProvider = Provider<SmsBridge>((ref) => SmsBridge());

final enabledProviderIdsProvider = FutureProvider<Set<String>>((ref) {
  return ref.watch(smsBridgeProvider).getEnabledProviderIds();
});

final enabledDirectionsProvider = FutureProvider<Set<String>>((ref) {
  return ref.watch(smsBridgeProvider).getEnabledDirections();
});

final providerDirectionsProvider = FutureProvider<Map<String, Set<String>>>((
  ref,
) {
  return ref.watch(smsBridgeProvider).getProviderDirections();
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(
    ref.watch(databaseProvider),
    TransactionParser(),
  );
});

final transactionsProvider = StreamProvider((ref) {
  return ref.watch(transactionRepositoryProvider).watchTransactions();
});

final dailySummaryProvider = StreamProvider.family<DailySummary, int>((
  ref,
  startMillis,
) {
  return ref.watch(databaseProvider).watchDailySummary(startMillis);
});
