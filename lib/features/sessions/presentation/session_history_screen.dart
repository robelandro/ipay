import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../features/transactions/domain/parsed_transaction.dart';

class SessionHistoryScreen extends ConsumerStatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  ConsumerState<SessionHistoryScreen> createState() =>
      _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends ConsumerState<SessionHistoryScreen> {
  late Future<List<LiveSessionRecord>> _sessions;

  @override
  void initState() {
    super.initState();
    _sessions = ref.read(databaseProvider).getSessions();
  }

  void _reload() {
    setState(() => _sessions = ref.read(databaseProvider).getSessions());
  }

  void _openSession(LiveSessionRecord session) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionDetailScreen(session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sessions'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Refresh sessions',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<LiveSessionRecord>>(
        future: _sessions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            );
          }
          if (snapshot.hasError) {
            return const _CenteredNotice(
              message: 'Session history could not be loaded.',
            );
          }
          final sessions = snapshot.data ?? const <LiveSessionRecord>[];
          if (sessions.isEmpty) {
            return const _CenteredNotice(
              message:
                  'No sessions yet. Start the live display to create the first session.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            itemCount: sessions.length,
            separatorBuilder: (context, index) => const SizedBox(height: 9),
            itemBuilder: (context, index) => _SessionTile(
              session: sessions[index],
              onTap: () => _openSession(sessions[index]),
            ),
          );
        },
      ),
    );
  }
}

class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({required this.session, super.key});

  final LiveSessionRecord session;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  late Future<List<StoredTransaction>> _transactions;

  @override
  void initState() {
    super.initState();
    _transactions = ref
        .read(databaseProvider)
        .getSessionTransactions(widget.session.id);
  }

  Future<void> _copySessionId() async {
    await Clipboard.setData(ClipboardData(text: widget.session.id));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Session ID copied')));
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Scaffold(
      appBar: AppBar(title: const Text('Session detail')),
      body: FutureBuilder<List<StoredTransaction>>(
        future: _transactions,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            );
          }
          if (snapshot.hasError) {
            return const _CenteredNotice(
              message: 'This session could not be opened.',
            );
          }
          final transactions = snapshot.data ?? const <StoredTransaction>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
            children: [
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: AppColors.paleBlue,
                  border: Border.all(color: AppColors.divider),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.endedAtMillis == null
                                ? 'Current session'
                                : 'Saved session',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          onPressed: _copySessionId,
                          tooltip: 'Copy full session ID',
                          icon: const Icon(Icons.copy_rounded),
                        ),
                      ],
                    ),
                    SelectableText(
                      'Session ID  ${session.id}',
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${_formatDateTime(session.startedAtMillis)}  →  ${session.endedAtMillis == null ? 'In progress' : _formatDateTime(session.endedAtMillis!)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 11),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        Text('Transactions  ${session.transactionCount}'),
                        Text(
                          'Received  ETB ${_formatMoney(session.incomingTotalMinor)}',
                        ),
                        Text(
                          'Sent  ETB ${_formatMoney(session.outgoingTotalMinor)}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Transactions in this session',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 9),
              if (transactions.isEmpty)
                const _CenteredNotice(
                  message:
                      'No recognized transactions were saved in this session.',
                )
              else
                for (final transaction in transactions)
                  _TransactionTile(transaction: transaction),
            ],
          );
        },
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.onTap});

  final LiveSessionRecord session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = session.endedAtMillis == null;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.divider),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatDate(session.startedAtMillis),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: active ? AppColors.paleGold : AppColors.paleBlue,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      active ? 'In progress' : 'Complete',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${_formatTime(session.startedAtMillis)}  →  ${session.endedAtMillis == null ? 'now' : _formatTime(session.endedAtMillis!)}  ·  ${session.transactionCount} transactions',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'ID  ${session.id}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.mutedInk,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final StoredTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final incoming = transaction.direction == TransactionDirection.incoming;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: [
          Icon(
            incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: incoming ? AppColors.primaryBlue : AppColors.secondaryRed,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.provider,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  _formatDateTime(transaction.receivedAtMillis),
                  style: const TextStyle(
                    color: AppColors.mutedInk,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${incoming ? '+' : '−'} ETB ${_formatMoney(transaction.amountMinor)}',
            style: TextStyle(
              color: incoming ? AppColors.primaryBlue : AppColors.secondaryRed,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CenteredNotice extends StatelessWidget {
  const _CenteredNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

String _formatDateTime(int millis) =>
    '${_formatDate(millis)} ${_formatTime(millis)}';

String _formatDate(int millis) {
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  return '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year}';
}

String _formatTime(int millis) {
  final date = DateTime.fromMillisecondsSinceEpoch(millis);
  return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String _month(int month) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][month - 1];

String _formatMoney(int amountMinor) {
  final whole = (amountMinor ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '$whole.${(amountMinor % 100).toString().padLeft(2, '0')}';
}
