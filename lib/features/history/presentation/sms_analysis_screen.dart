import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/models/inbox_scan_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/parsed_transaction.dart';

const _primaryBlue = AppColors.primaryBlue;
const _line = AppColors.divider;
const _muted = AppColors.mutedInk;

class SmsAnalysisScreen extends ConsumerStatefulWidget {
  const SmsAnalysisScreen({super.key});

  @override
  ConsumerState<SmsAnalysisScreen> createState() => _SmsAnalysisScreenState();
}

class _SmsAnalysisScreenState extends ConsumerState<SmsAnalysisScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  bool _busy = false;
  _AnalysisResult? _result;

  @override
  void initState() {
    super.initState();
    final today = _dateOnly(DateTime.now());
    _endDate = today;
    _startDate = today.subtract(const Duration(days: 6));
  }

  Future<void> _chooseDate({required bool start}) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: start ? _startDate : _endDate,
      firstDate: DateTime(2010),
      lastDate: _dateOnly(DateTime.now()),
      helpText: start ? 'Choose start date' : 'Choose end date',
    );
    if (chosen == null || !mounted) return;
    setState(() {
      if (start) {
        _startDate = _dateOnly(chosen);
      } else {
        _endDate = _dateOnly(chosen);
      }
      _result = null;
    });
  }

  Future<void> _analyzeInbox() async {
    if (_busy) return;
    if (_endDate.isBefore(_startDate)) {
      _showMessage('End date must be the same as or later than start date.');
      return;
    }

    setState(() {
      _busy = true;
      _result = null;
    });

    try {
      final bridge = ref.read(smsBridgeProvider);
      var permitted = await bridge.hasReadPermission();
      if (!permitted) permitted = await bridge.requestReadPermission();
      if (!permitted) {
        if (mounted) {
          _showMessage(
            'Read SMS permission is needed to analyze inbox history.',
          );
        }
        return;
      }

      final providerDirections = await bridge.getProviderDirections();
      final enabled = providerDirections.entries
          .where((entry) => entry.value.isNotEmpty)
          .map((entry) => entry.key)
          .toSet();
      final enabledDirections = providerDirections.values
          .expand((dirs) => dirs)
          .toSet();
      if (enabled.isEmpty) {
        if (mounted) {
          _showMessage(
            'Enable at least one provider direction in Settings first.',
          );
        }
        return;
      }

      final startMillis = _startDate.millisecondsSinceEpoch;
      final endMillisExclusive = _endDate
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch;
      final inbox = await bridge.queryInbox(
        startMillis: startMillis,
        endMillisExclusive: endMillisExclusive,
        providerIds: enabled,
      );
      final counts = await _processInbox(
        inbox,
        enabled,
        enabledDirections,
        providerDirections,
      );
      if (!mounted) return;
      setState(() => _result = counts);
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(
          error.code == 'sms_query_denied'
              ? 'Android denied access to the selected SMS.'
              : 'Could not analyze the selected SMS range.',
        );
      }
    } on Object {
      if (mounted) _showMessage('Could not analyze the selected SMS range.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_AnalysisResult> _processInbox(
    InboxScanResult inbox,
    Set<String> enabled,
    Set<String> enabledDirections,
    Map<String, Set<String>> providerDirections,
  ) async {
    var ignored = 0;
    var newlySaved = 0;
    var alreadySaved = 0;
    final recognized = <String, ParsedTransaction>{};
    final repository = ref.read(transactionRepositoryProvider);

    final outcomes = await repository.analyzeHistoricalBatch(
      inbox.messages,
      enabledProviderIds: enabled,
      enabledDirections: enabledDirections,
      providerDirections: providerDirections,
    );
    for (final outcome in outcomes) {
      final transaction = outcome.transaction;
      if (transaction == null) {
        ignored++;
        continue;
      }
      recognized[transaction.sourceKey] = transaction;
      if (outcome.disposition == IngestDisposition.inserted) {
        newlySaved++;
      } else if (outcome.disposition == IngestDisposition.duplicate) {
        alreadySaved++;
      }
    }

    final transactions = recognized.values.toList()
      ..sort(
        (left, right) =>
            right.receivedAtMillis.compareTo(left.receivedAtMillis),
      );
    final receivedTotal = transactions
        .where(
          (transaction) =>
              transaction.direction == TransactionDirection.incoming,
        )
        .fold<int>(0, (total, transaction) => total + transaction.amountMinor);

    return _AnalysisResult(
      scanned: inbox.messages.length,
      ignored: ignored,
      newlySaved: newlySaved,
      alreadySaved: alreadySaved,
      truncated: inbox.truncated,
      transactions: transactions,
      receivedTotalMinor: receivedTotal,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final enabledIds = ref.watch(enabledProviderIdsProvider).valueOrNull;
    final enabledDirections = ref.watch(enabledDirectionsProvider).valueOrNull;
    final enabledCount = enabledIds?.length ?? 0;
    final directionNames = (enabledDirections ?? const <String>{'incoming'})
        .map((direction) => direction == 'incoming' ? 'incoming' : 'outgoing')
        .join(' and ');

    return Scaffold(
      appBar: AppBar(title: const Text('Analyze SMS inbox')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Text(
            'Choose a date range',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 7),
          Text(
            'Scan inbox messages from enabled providers and save recognized transfers to this phone’s local history.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _DateButton(
                label: 'From',
                value: _formatDate(_startDate),
                onPressed: () => _chooseDate(start: true),
              ),
              _DateButton(
                label: 'To',
                value: _formatDate(_endDate),
                onPressed: () => _chooseDate(start: false),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.paleBlue,
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              enabledCount == 0
                  ? 'No providers are enabled. Choose providers in Settings before scanning.'
                  : '$enabledCount provider${enabledCount == 1 ? '' : 's'} enabled; tracking $directionNames transfers. The scan is limited to this date range and matching sender IDs. Message bodies are parsed on-device and are not saved as raw text.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _analyzeInbox,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.manage_search_rounded),
              label: Text(_busy ? 'Analyzing…' : 'Analyze and save locally'),
            ),
          ),
          if (_result case final result?) ...[
            const SizedBox(height: 22),
            _ResultsPanel(result: result),
          ],
        ],
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final String value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.calendar_today_outlined, size: 17),
      label: Text('$label  $value'),
    );
  }
}

class _ResultsPanel extends StatelessWidget {
  const _ResultsPanel({required this.result});

  final _AnalysisResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Analysis result', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            _Metric(label: 'Scanned', value: '${result.scanned}'),
            _Metric(
              label: 'Recognized',
              value: '${result.transactions.length}',
            ),
            _Metric(label: 'Newly saved', value: '${result.newlySaved}'),
            _Metric(label: 'Already saved', value: '${result.alreadySaved}'),
            _Metric(label: 'Not tracked', value: '${result.ignored}'),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _primaryBlue,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            'Incoming total  ·  ETB ${_formatMoney(result.receivedTotalMinor)}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
        ),
        if (result.truncated) ...[
          const SizedBox(height: 9),
          const Text(
            'The scan reached the 5,000-message safety limit. Narrow the date range to analyze the remaining messages.',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
        ],
        const SizedBox(height: 16),
        if (result.transactions.isEmpty)
          const Text(
            'No supported transfer messages were found in this date range.',
            style: TextStyle(color: _muted),
          )
        else ...[
          Text(
            'Recognized transfers',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final transaction in result.transactions.take(60))
            _TransactionRow(transaction: transaction),
          if (result.transactions.length > 60)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Showing the first 60 recognized messages.',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
            ),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 105),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction});

  final ParsedTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final incoming = transaction.direction == TransactionDirection.incoming;
    final date = DateTime.fromMillisecondsSinceEpoch(
      transaction.receivedAtMillis,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: incoming ? _primaryBlue : AppColors.secondaryRed,
            size: 19,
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
                  '${_formatDate(date)} · ${_twoDigits(date.hour)}:${_twoDigits(date.minute)}',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${incoming ? '+' : '−'} ETB ${_formatMoney(transaction.amountMinor)}',
            style: TextStyle(
              color: incoming ? _primaryBlue : AppColors.secondaryRed,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisResult {
  const _AnalysisResult({
    required this.scanned,
    required this.ignored,
    required this.newlySaved,
    required this.alreadySaved,
    required this.truncated,
    required this.transactions,
    required this.receivedTotalMinor,
  });

  final int scanned;
  final int ignored;
  final int newlySaved;
  final int alreadySaved;
  final bool truncated;
  final List<ParsedTransaction> transactions;
  final int receivedTotalMinor;
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _formatDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

String _formatMoney(int amountMinor) {
  final whole = (amountMinor ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '$whole.${(amountMinor % 100).toString().padLeft(2, '0')}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
