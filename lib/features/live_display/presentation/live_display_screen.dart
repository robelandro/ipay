import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/models/incoming_sms.dart';
import '../../../core/platform/sms_bridge.dart';
import '../../../core/theme/app_colors.dart';
import '../../history/presentation/sms_analysis_screen.dart';
import '../../sessions/presentation/session_history_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../transactions/data/transaction_repository.dart';
import '../../transactions/domain/parsed_transaction.dart';

const _primaryBlue = AppColors.primaryBlue;
const _muted = AppColors.mutedInk;

class LiveDisplayScreen extends ConsumerStatefulWidget {
  const LiveDisplayScreen({super.key});

  @override
  ConsumerState<LiveDisplayScreen> createState() => _LiveDisplayScreenState();
}

class _LiveDisplayScreenState extends ConsumerState<LiveDisplayScreen>
    with WidgetsBindingObserver {
  final _pageController = PageController();
  StreamSubscription<IncomingSms>? _smsSubscription;
  Timer? _slideshowTimer;
  Timer? _batteryBannerTimer;
  bool _listening = false;
  bool _hasPermission = false;
  bool _hasSession = false;
  bool _slideshowPaused = false;
  bool _focusMode = false;
  bool _paymentSoundEnabled = false;
  bool _batteryOptimizationIgnored = false;
  bool _batteryBannerDismissed = false;
  bool _busy = false;
  int _currentPage = 0;
  int _lastSlideCount = -1;
  List<StoredTransaction>? _pausedSnapshot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _smsSubscription = ref
        .read(smsBridgeProvider)
        .incomingMessages
        .listen(
          _processSms,
          onError: (_) {
            if (mounted) {
              _showMessage(context.l10n.smsListenerDisconnected);
            }
          },
        );
    _initializeListenerState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _smsSubscription?.cancel();
    _slideshowTimer?.cancel();
    _batteryBannerTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _initializeListenerState();
  }

  Future<void> _initializeListenerState() async {
    final bridge = ref.read(smsBridgeProvider);
    try {
      final results = await Future.wait([
        bridge.hasReceivePermission(),
        bridge.isListeningEnabled(),
        bridge.isFocusModeEnabled(),
        bridge.isSlideshowPaused(),
        bridge.isBatteryOptimizationIgnored(),
        bridge.isPaymentSoundEnabled(),
      ]);
      final repository = ref.read(transactionRepositoryProvider);
      var sessionId = await repository.activeSessionId();
      final listening = results[0] && results[1];
      if (listening && sessionId == null) {
        await repository.startNewSession();
        sessionId = await repository.activeSessionId();
      }
      if (!mounted) return;
      setState(() {
        _hasPermission = results[0];
        _listening = listening;
        _hasSession = sessionId != null;
        _focusMode = results[2];
        _slideshowPaused = results[3];
        _batteryOptimizationIgnored = results[4];
        _paymentSoundEnabled = results[5];
        if (!results[4]) _batteryBannerDismissed = false;
        _pausedSnapshot = null;
      });
      _scheduleBatteryBannerAutoHide();
      await bridge.setDisplayAwake(listening);
      if (listening) await _importPendingMessages();
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotReadStatus);
    }
  }

  void _scheduleBatteryBannerAutoHide() {
    _batteryBannerTimer?.cancel();
    if (!_listening ||
        !_batteryOptimizationIgnored ||
        _batteryBannerDismissed) {
      return;
    }
    _batteryBannerTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _batteryBannerDismissed = true);
    });
  }

  Future<bool> _ensureReceivePermission(SmsBridge bridge) async {
    var permitted = await bridge.hasReceivePermission();
    if (!permitted) permitted = await bridge.requestReceivePermission();
    if (!permitted && mounted) {
      _showMessage(context.l10n.allowSmsAccess);
    }
    return permitted;
  }

  Future<void> _startListening() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bridge = ref.read(smsBridgeProvider);
      if (!await _ensureReceivePermission(bridge)) return;
      final repository = ref.read(transactionRepositoryProvider);
      if (await repository.activeSessionId() == null) {
        await repository.startNewSession();
      }
      await bridge.setListeningEnabled(true);
      await bridge.setDisplayAwake(true);
      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _hasSession = true;
        _listening = true;
      });
      _scheduleBatteryBannerAutoHide();
      await _importPendingMessages();
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotStartListening);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startNewSession() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bridge = ref.read(smsBridgeProvider);
      if (!await _ensureReceivePermission(bridge)) return;

      // Drain any queued messages into the session they arrived in before closing it.
      await _importPendingMessages();
      await ref.read(transactionRepositoryProvider).startNewSession();
      await bridge.setSlideshowPaused(false);
      await bridge.setListeningEnabled(true);
      await bridge.setDisplayAwake(true);
      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _hasSession = true;
        _listening = true;
        _slideshowPaused = false;
        _pausedSnapshot = null;
        _currentPage = 0;
        _lastSlideCount = -1;
      });
      _slideshowTimer?.cancel();
      await _importPendingMessages();
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotStartSession);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleSlideshow() async {
    if (_busy) return;
    final pause = !_slideshowPaused;
    if (pause) {
      final current = ref.read(transactionsProvider).value;
      _pausedSnapshot = current?.take(12).toList(growable: false);
      _slideshowTimer?.cancel();
    } else {
      _pausedSnapshot = null;
      _lastSlideCount = -1;
    }
    setState(() => _slideshowPaused = pause);
    try {
      await ref.read(smsBridgeProvider).setSlideshowPaused(pause);
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotSavePauseSetting);
    }
  }

  Future<void> _toggleFocusMode() async {
    final enabled = !_focusMode;
    setState(() => _focusMode = enabled);
    try {
      await ref.read(smsBridgeProvider).setFocusModeEnabled(enabled);
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotSaveFocusMode);
    }
  }

  Future<void> _togglePaymentSound() async {
    final enabled = !_paymentSoundEnabled;
    setState(() => _paymentSoundEnabled = enabled);
    try {
      await ref.read(smsBridgeProvider).setPaymentSoundEnabled(enabled);
      if (enabled && mounted) {
        final l10n = context.l10n;
        await ref
            .read(smsBridgeProvider)
            .speakPayment(
              l10n.voiceEnabledAnnouncement,
              languageCode: l10n.locale.languageCode,
            );
      }
    } on PlatformException {
      if (mounted) _showMessage(context.l10n.couldNotSaveSoundSetting);
    }
  }

  Future<void> _toggleLanguage() {
    final current = ref.read(appLocaleProvider).languageCode;
    return ref
        .read(appLocaleProvider.notifier)
        .setLocale(current == 'am' ? 'en' : 'am');
  }

  Future<void> _requestBatteryExemption() async {
    try {
      await ref.read(smsBridgeProvider).requestBatteryOptimizationExemption();
    } on PlatformException {
      if (mounted) {
        _showMessage(context.l10n.openBatterySettings);
      }
    }
  }

  Future<void> _importPendingMessages() async {
    final pending = await ref.read(smsBridgeProvider).getPendingMessages();
    for (final sms in pending) {
      await _processSms(sms);
    }
  }

  Future<void> _processSms(IncomingSms sms) async {
    try {
      final bridge = ref.read(smsBridgeProvider);
      final providerDirections = await bridge.getProviderDirections();
      final enabledProviderIds = providerDirections.entries
          .where((entry) => entry.value.isNotEmpty)
          .map((entry) => entry.key)
          .toSet();
      final enabledDirections = providerDirections.values
          .expand((dirs) => dirs)
          .toSet();
      final outcome = await ref
          .read(transactionRepositoryProvider)
          .ingestLive(
            sms,
            enabledProviderIds: enabledProviderIds,
            enabledDirections: enabledDirections,
            providerDirections: providerDirections,
          );
      await bridge.acknowledgeMessages([sms.key]);
      final tx = outcome.transaction;
      if (outcome.disposition == IngestDisposition.inserted &&
          tx != null &&
          _paymentSoundEnabled &&
          mounted) {
        final l10n = context.l10n;
        final announcement = l10n.paymentAnnouncement(
          incoming: tx.direction == TransactionDirection.incoming,
          amountMinor: tx.amountMinor,
          provider: tx.provider,
        );
        await bridge.speakPayment(
          announcement,
          languageCode: l10n.locale.languageCode,
        );
      }
    } on Object {
      // Leave this item in the native queue and retry when the app resumes.
    }
  }

  void _updateSlideshow(int count) {
    if (_lastSlideCount == count) return;
    _lastSlideCount = count;
    _slideshowTimer?.cancel();
    if (!_slideshowPaused) {
      _currentPage = 0;
      if (_pageController.hasClients) _pageController.jumpToPage(0);
    }
    if (_listening && !_slideshowPaused && count > 1) {
      _slideshowTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!_pageController.hasClients || !mounted || _slideshowPaused) return;
        final nextPage = (_currentPage + 1) % count;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _openAnalysis() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SmsAnalysisScreen()));
  }

  void _openSessions() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SessionHistoryScreen()),
    );
  }

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final transactionsValue = ref.watch(transactionsProvider);
    final now = DateTime.now();
    final dayStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).millisecondsSinceEpoch;
    final dailySummaryValue = ref.watch(dailySummaryProvider(dayStart));

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 560;
            final horizontalPadding = constraints.maxWidth < 380 ? 12.0 : 22.0;
            final pagerHeight = _focusMode
                ? (constraints.maxHeight * (compact ? 0.36 : 0.48))
                      .clamp(compact ? 126.0 : 250.0, compact ? 185.0 : 460.0)
                      .toDouble()
                : (constraints.maxHeight * (compact ? 0.34 : 0.41))
                      .clamp(compact ? 126.0 : 220.0, compact ? 170.0 : 350.0)
                      .toDouble();

            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    compact ? 8 : 14,
                    horizontalPadding,
                    compact ? 10 : 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TopBar(
                        listening: _listening,
                        hasPermission: _hasPermission,
                        focusMode: _focusMode,
                        soundEnabled: _paymentSoundEnabled,
                        onAnalysis: _openAnalysis,
                        onSessions: _openSessions,
                        onSettings: _openSettings,
                        onToggleFocus: _toggleFocusMode,
                        onToggleSound: _togglePaymentSound,
                        onToggleLanguage: _toggleLanguage,
                      ),
                      if (_listening &&
                          (!_batteryOptimizationIgnored ||
                              !_batteryBannerDismissed)) ...[
                        const SizedBox(height: 8),
                        _BatteryStatusBanner(
                          unrestricted: _batteryOptimizationIgnored,
                          onOpenSettings: _requestBatteryExemption,
                          compact: compact,
                        ),
                      ],
                      if (!_focusMode) ...[
                        SizedBox(height: compact ? 10 : 22),
                        Text(
                          l10n.liveTransactions,
                          style: compact
                              ? Theme.of(
                                  context,
                                ).textTheme.titleLarge?.copyWith(fontSize: 25)
                              : Theme.of(context).textTheme.headlineMedium,
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${l10n.weekday(now.weekday)}, ${now.day} ${l10n.month(now.month)}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                        SizedBox(height: compact ? 10 : 18),
                        dailySummaryValue.when(
                          loading: () => _SummaryPanel(
                            title: l10n.receivedToday,
                            totalMinor: 0,
                            count: 0,
                            compact: compact,
                          ),
                          error: (error, stackTrace) => _SummaryPanel(
                            title: l10n.receivedToday,
                            totalMinor: 0,
                            count: 0,
                            compact: compact,
                          ),
                          data: (summary) => _SummaryPanel(
                            title: l10n.receivedToday,
                            totalMinor: summary.totalMinor,
                            count: summary.count,
                            compact: compact,
                          ),
                        ),
                        SizedBox(height: compact ? 11 : 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.recentActivity,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: compact
                                    ? Theme.of(context).textTheme.titleMedium
                                    : Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _slideshowPaused
                                    ? l10n.pausedStillRecording
                                    : (_listening
                                          ? l10n.rotatesEvery6Sec
                                          : l10n.newestFirst),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontSize: compact ? 12 : null),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        SizedBox(height: compact ? 8 : 14),
                        transactionsValue.when(
                          loading: () => _SummaryPanel(
                            title: l10n.sessionReceived,
                            totalMinor: 0,
                            count: 0,
                            compact: true,
                          ),
                          error: (error, stackTrace) => _SummaryPanel(
                            title: l10n.sessionReceived,
                            totalMinor: 0,
                            count: 0,
                            compact: true,
                          ),
                          data: (transactions) {
                            final incoming = transactions.where(
                              (tx) =>
                                  tx.direction == TransactionDirection.incoming,
                            );
                            final total = incoming.fold<int>(
                              0,
                              (sum, tx) => sum + tx.amountMinor,
                            );
                            return _SummaryPanel(
                              title: l10n.sessionReceived,
                              totalMinor: total,
                              count: incoming.length,
                              compact: true,
                            );
                          },
                        ),
                        SizedBox(height: compact ? 8 : 12),
                      ],
                      SizedBox(
                        height: pagerHeight,
                        child: transactionsValue.when(
                          loading: () => const Center(
                            child: CircularProgressIndicator(
                              color: _primaryBlue,
                            ),
                          ),
                          error: (error, stackTrace) => const _StorageError(),
                          data: (transactions) {
                            final latest = transactions
                                .take(12)
                                .toList(growable: false);
                            if (_slideshowPaused && _pausedSnapshot == null) {
                              _pausedSnapshot = latest;
                            }
                            final visible = _slideshowPaused
                                ? (_pausedSnapshot ?? latest)
                                : latest;
                            _updateSlideshow(visible.length);
                            if (visible.isEmpty) return const _EmptyActivity();
                            return PageView.builder(
                              controller: _pageController,
                              itemCount: visible.length,
                              onPageChanged: (page) =>
                                  setState(() => _currentPage = page),
                              itemBuilder: (context, index) =>
                                  _TransactionSlide(
                                    transaction: visible[index],
                                    pageNumber: index + 1,
                                    pageCount: visible.length,
                                    compact: compact,
                                  ),
                            );
                          },
                        ),
                      ),
                      SizedBox(height: compact ? 9 : 14),
                      Row(
                        children: [
                          Expanded(
                            child: _listening
                                ? OutlinedButton.icon(
                                    onPressed: _busy ? null : _toggleSlideshow,
                                    icon: Icon(
                                      _slideshowPaused
                                          ? Icons.play_arrow_rounded
                                          : Icons.pause_rounded,
                                    ),
                                    label: Text(
                                      _slideshowPaused
                                          ? l10n.resume
                                          : l10n.pause,
                                    ),
                                  )
                                : FilledButton.icon(
                                    onPressed: _busy ? null : _startListening,
                                    icon: _busy
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.play_arrow_rounded),
                                    label: Text(
                                      _busy
                                          ? l10n.starting
                                          : (_hasSession
                                                ? l10n.resumeLive
                                                : l10n.startLiveDisplay),
                                    ),
                                  ),
                          ),
                          if (_hasSession) ...[
                            const SizedBox(width: 8),
                            Tooltip(
                              message: l10n.newSessionTooltip,
                              child: OutlinedButton.icon(
                                onPressed: _busy ? null : _startNewSession,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.restart_alt_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  compact ? l10n.newShort : l10n.newSession,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: compact ? 5 : 9),
                      Center(
                        child: Text(
                          l10n.disclaimer,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.listening,
    required this.hasPermission,
    required this.focusMode,
    required this.soundEnabled,
    required this.onAnalysis,
    required this.onSessions,
    required this.onSettings,
    required this.onToggleFocus,
    required this.onToggleSound,
    required this.onToggleLanguage,
  });

  final bool listening;
  final bool hasPermission;
  final bool focusMode;
  final bool soundEnabled;
  final VoidCallback onAnalysis;
  final VoidCallback onSessions;
  final VoidCallback onSettings;
  final VoidCallback onToggleFocus;
  final VoidCallback onToggleSound;
  final VoidCallback onToggleLanguage;

  Widget _brand(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _primaryBlue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'i',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 23,
              height: 1,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            context.l10n.brandTag,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontSize: 15),
          ),
        ),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    final l10n = context.l10n;
    Widget action({
      required String tooltip,
      required VoidCallback onPressed,
      required IconData icon,
    }) {
      return IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 20),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        action(
          tooltip: l10n.switchLanguageTooltip,
          onPressed: onToggleLanguage,
          icon: Icons.language_rounded,
        ),
        action(
          tooltip: soundEnabled
              ? l10n.mutePaymentSound
              : l10n.enablePaymentSound,
          onPressed: onToggleSound,
          icon: soundEnabled
              ? Icons.volume_up_rounded
              : Icons.volume_off_rounded,
        ),
        action(
          tooltip: focusMode ? l10n.exitFocusMode : l10n.enterFocusMode,
          onPressed: onToggleFocus,
          icon: focusMode
              ? Icons.center_focus_strong_rounded
              : Icons.center_focus_weak_rounded,
        ),
        if (!focusMode) ...[
          action(
            tooltip: l10n.analyzeSmsHistory,
            onPressed: onAnalysis,
            icon: Icons.manage_search_rounded,
          ),
          action(
            tooltip: l10n.savedLiveSessions,
            onPressed: onSessions,
            icon: Icons.history_rounded,
          ),
          action(
            tooltip: l10n.settings,
            onPressed: onSettings,
            icon: Icons.tune_rounded,
          ),
        ],
      ],
    );
  }

  Widget _statusBadge(BuildContext context) {
    final l10n = context.l10n;
    final status = listening
        ? l10n.listening
        : (hasPermission ? l10n.paused : l10n.setup);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: listening ? AppColors.paleBlue : const Color(0xFFE9ECF1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: listening ? _primaryBlue : _muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            status,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 430) {
          return Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: _brand(context)),
                  const SizedBox(width: 8),
                  _statusBadge(context),
                ],
              ),
              Align(alignment: Alignment.centerRight, child: _actions(context)),
            ],
          );
        }
        return Row(
          children: [
            _brand(context),
            const Spacer(),
            _actions(context),
            _statusBadge(context),
          ],
        );
      },
    );
  }
}

class _BatteryStatusBanner extends StatelessWidget {
  const _BatteryStatusBanner({
    required this.unrestricted,
    required this.onOpenSettings,
    required this.compact,
  });

  final bool unrestricted;
  final VoidCallback onOpenSettings;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 11 : 13,
        vertical: compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: unrestricted ? AppColors.paleBlue : AppColors.paleGold,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                unrestricted
                    ? Icons.shield_rounded
                    : Icons.battery_alert_rounded,
                color: unrestricted
                    ? AppColors.primaryBlue
                    : const Color(0xFF8A6510),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  unrestricted
                      ? context.l10n.batteryUnrestricted
                      : context.l10n.batteryRestricted,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: compact ? 12 : 13,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          if (!unrestricted) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings_outlined, size: 17),
                label: Text(context.l10n.allowBackgroundActivity),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({
    required this.totalMinor,
    required this.count,
    required this.title,
    this.compact = false,
  });

  final int totalMinor;
  final int count;
  final String title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9)
          : const EdgeInsets.fromLTRB(18, 14, 18, 15),
      decoration: BoxDecoration(
        color: AppColors.paleBlue,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: _muted, fontSize: compact ? 12 : 14),
                ),
                const SizedBox(height: 4),
                Text(
                  '${context.l10n.etb} ${_formatMoney(totalMinor)}',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontSize: compact ? 20 : 24),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 42, color: AppColors.divider),
          SizedBox(width: compact ? 12 : 18),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.payments,
                style: TextStyle(color: _muted, fontSize: compact ? 12 : 14),
              ),
              const SizedBox(height: 4),
              Text(
                '$count',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontSize: compact ? 20 : 24),
              ),
            ],
          ),
          const SizedBox(width: 5),
        ],
      ),
    );
  }
}

class _EmptyActivity extends StatelessWidget {
  const _EmptyActivity();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            context.l10n.readyForNextPayment,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.emptyLiveSubtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _TransactionSlide extends StatelessWidget {
  const _TransactionSlide({
    required this.transaction,
    required this.pageNumber,
    required this.pageCount,
    required this.compact,
  });

  final StoredTransaction transaction;
  final int pageNumber;
  final int pageCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final incoming = transaction.direction == TransactionDirection.incoming;
    final date = DateTime.fromMillisecondsSinceEpoch(
      transaction.receivedAtMillis,
    );
    final accent = incoming ? AppColors.primaryBlue : AppColors.secondaryRed;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.all(compact ? 12 : 22),
      decoration: BoxDecoration(
        color: incoming ? AppColors.primaryBlue : AppColors.paleRed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                color: incoming ? AppColors.paleBlue : accent,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  incoming
                      ? context.l10n.paymentReceived
                      : context.l10n.transferSent,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: incoming ? AppColors.paleBlue : accent,
                    fontSize: compact ? 11 : 13,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$pageNumber / $pageCount',
                style: TextStyle(
                  color: incoming ? AppColors.paleBlue : accent,
                  fontSize: compact ? 11 : 13,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            '${incoming ? '+' : '−'} ${context.l10n.etb} ${_formatMoney(transaction.amountMinor)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: incoming ? Colors.white : AppColors.ink,
              fontSize: compact ? 26 : 34,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          SizedBox(height: compact ? 4 : 10),
          Text(
            transaction.provider,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: incoming ? Colors.white : accent,
              fontSize: compact ? 16 : 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${context.l10n.weekday(date.weekday)}, ${date.day} ${context.l10n.month(date.month)}  ·  ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
            style: TextStyle(
              color: incoming ? AppColors.paleBlue : _muted,
              fontSize: compact ? 12 : 14,
            ),
          ),
          const Spacer(),
          if (!compact) ...[
            Divider(
              color: incoming
                  ? const Color(0x4DFFFFFF)
                  : AppColors.secondaryRed,
              height: 1,
            ),
            const SizedBox(height: 12),
            Text(
              incoming
                  ? context.l10n.smsNoticeIncoming
                  : context.l10n.smsNoticeOutgoing,
              style: TextStyle(
                color: incoming ? AppColors.paleBlue : _muted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StorageError extends StatelessWidget {
  const _StorageError();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(context.l10n.storageError, textAlign: TextAlign.center),
    );
  }
}

String _formatMoney(int amountMinor) {
  final whole = (amountMinor ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  return '$whole.${(amountMinor % 100).toString().padLeft(2, '0')}';
}
