import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/platform/sms_bridge.dart';
import '../features/transactions/data/transaction_repository.dart';
import '../features/transactions/domain/transaction_parser.dart';

class AppLocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    _loadSavedLocale();
    return const Locale('en');
  }

  Future<void> _loadSavedLocale() async {
    try {
      final code = await ref.read(smsBridgeProvider).getAppLanguage();
      if (code == 'am' || code == 'en') {
        state = Locale(code);
      }
    } on Object {
      // Keep default English locale when platform channel is unavailable.
    }
  }

  Future<void> setLocale(String languageCode) async {
    final safe = languageCode == 'am' ? 'am' : 'en';
    state = Locale(safe);
    try {
      await ref.read(smsBridgeProvider).setAppLanguage(safe);
    } on Object {
      // Ignore persistence errors in non-platform environments.
    }
  }
}

final appLocaleProvider = NotifierProvider<AppLocaleNotifier, Locale>(
  AppLocaleNotifier.new,
);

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
