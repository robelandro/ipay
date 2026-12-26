import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/sms/supported_provider.dart';
import '../../../core/theme/app_colors.dart';

const _primaryBlue = AppColors.primaryBlue;
const _line = AppColors.divider;
const _muted = AppColors.mutedInk;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Map<String, Set<String>> _providerDirections = <String, Set<String>>{};
  bool _focusMode = false;
  bool _paymentSoundEnabled = false;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final bridge = ref.read(smsBridgeProvider);
      final providerDirections = await bridge.getProviderDirections();
      final focusMode = await bridge.isFocusModeEnabled();
      final paymentSound = await bridge.isPaymentSoundEnabled();
      if (!mounted) return;
      setState(() {
        _providerDirections = {
          for (final provider in supportedProviders)
            provider.id: {...(providerDirections[provider.id] ?? const {})},
        };
        _focusMode = focusMode;
        _paymentSoundEnabled = paymentSound;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(context.l10n.couldNotLoadSettings);
    }
  }

  Future<void> _saveDirections(Map<String, Set<String>> updated) async {
    setState(() {
      _saving = true;
      _providerDirections = updated;
    });
    try {
      await ref.read(smsBridgeProvider).setProviderDirections(updated);
      ref.invalidate(providerDirectionsProvider);
      ref.invalidate(enabledProviderIdsProvider);
      ref.invalidate(enabledDirectionsProvider);
    } on Object {
      if (mounted) {
        _showMessage(context.l10n.couldNotSaveProviderSettings);
        await _loadSettings();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleProviderDirection(
    String providerId,
    String direction,
    bool enabled,
  ) {
    final updated = {
      for (final entry in _providerDirections.entries)
        entry.key: {...entry.value},
    };
    final dirs = updated.putIfAbsent(providerId, () => <String>{});
    if (enabled) {
      dirs.add(direction);
    } else {
      dirs.remove(direction);
    }
    return _saveDirections(updated);
  }

  Future<void> _setDirectionForAll(String direction, bool enabled) {
    final updated = <String, Set<String>>{
      for (final provider in supportedProviders)
        provider.id: <String>{
          ...(_providerDirections[provider.id] ?? const <String>{}),
          if (enabled) direction,
        }..removeWhere((d) => !enabled && d == direction),
    };
    return _saveDirections(updated);
  }

  Future<void> _setAll(bool enabled) {
    final updated = {
      for (final provider in supportedProviders)
        provider.id: enabled ? {'incoming', 'outgoing'} : <String>{},
    };
    return _saveDirections(updated);
  }

  Future<void> _setFocusMode(bool enabled) async {
    setState(() {
      _saving = true;
      _focusMode = enabled;
    });
    try {
      await ref.read(smsBridgeProvider).setFocusModeEnabled(enabled);
    } on Object {
      if (mounted) {
        _showMessage(context.l10n.couldNotSaveFocusMode);
        await _loadSettings();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setPaymentSound(bool enabled) async {
    setState(() {
      _saving = true;
      _paymentSoundEnabled = enabled;
    });
    try {
      await ref.read(smsBridgeProvider).setPaymentSoundEnabled(enabled);
    } on Object {
      if (mounted) {
        _showMessage(context.l10n.couldNotSaveSoundSetting);
        await _loadSettings();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _testSound() async {
    try {
      final l10n = context.l10n;
      await ref
          .read(smsBridgeProvider)
          .speakPayment(
            l10n.samplePaymentAnnouncement,
            languageCode: l10n.locale.languageCode,
          );
    } on Object {
      if (mounted) _showMessage(context.l10n.couldNotPlaySound);
    }
  }

  Future<void> _setLanguage(String languageCode) {
    return ref.read(appLocaleProvider.notifier).setLocale(languageCode);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _allIncomingEnabled => supportedProviders.every(
    (p) => _providerDirections[p.id]?.contains('incoming') ?? false,
  );

  bool get _someIncomingEnabled => supportedProviders.any(
    (p) => _providerDirections[p.id]?.contains('incoming') ?? false,
  );

  bool get _allOutgoingEnabled => supportedProviders.every(
    (p) => _providerDirections[p.id]?.contains('outgoing') ?? false,
  );

  bool get _someOutgoingEnabled => supportedProviders.any(
    (p) => _providerDirections[p.id]?.contains('outgoing') ?? false,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currentLang = ref.watch(appLocaleProvider).languageCode;
    final incomingHeaderValue = _allIncomingEnabled
        ? true
        : (_someIncomingEnabled ? null : false);
    final outgoingHeaderValue = _allOutgoingEnabled
        ? true
        : (_someOutgoingEnabled ? null : false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _primaryBlue))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                // Language selector
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: _line),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.language,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.languageSubtitle,
                            style: const TextStyle(color: _muted, fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<String>(
                              segments: [
                                ButtonSegment(
                                  value: 'en',
                                  label: Text(l10n.english),
                                ),
                                ButtonSegment(
                                  value: 'am',
                                  label: Text(l10n.amharic),
                                ),
                              ],
                              selected: {currentLang},
                              onSelectionChanged: (selection) =>
                                  _setLanguage(selection.first),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Focus mode toggle
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: _line),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      value: _focusMode,
                      onChanged: _saving ? null : _setFocusMode,
                      activeTrackColor: _primaryBlue,
                      title: Text(
                        l10n.focusMode,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(l10n.focusModeSubtitle),
                    ),
                  ),
                ),
                // Payment sound toggle
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      side: const BorderSide(color: _line),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          key: const ValueKey('payment_sound_switch'),
                          value: _paymentSoundEnabled,
                          onChanged: _saving ? null : _setPaymentSound,
                          activeTrackColor: _primaryBlue,
                          title: Text(
                            l10n.paymentSound,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(l10n.paymentSoundSubtitle),
                        ),
                        if (_paymentSoundEnabled)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _testSound,
                                icon: const Icon(
                                  Icons.volume_up_rounded,
                                  size: 18,
                                ),
                                label: Text(l10n.testSound),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Text(
                  l10n.smsProviders,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.smsProvidersSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _setAll(true),
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: Text(l10n.enableAll),
                    ),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _setAll(false),
                      icon: const Icon(Icons.remove_done_rounded, size: 18),
                      label: Text(l10n.disableAll),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border.all(color: _line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        color: AppColors.paleBlue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.providerColumn,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            _HeaderCheckColumn(
                              label: l10n.incomingShort,
                              tooltip: l10n.toggleIncomingAll,
                              value: incomingHeaderValue,
                              activeColor: _primaryBlue,
                              onChanged: _saving
                                  ? null
                                  : (value) => _setDirectionForAll(
                                      'incoming',
                                      value ?? !_allIncomingEnabled,
                                    ),
                            ),
                            const SizedBox(width: 4),
                            _HeaderCheckColumn(
                              label: l10n.outgoingShort,
                              tooltip: l10n.toggleOutgoingAll,
                              value: outgoingHeaderValue,
                              activeColor: AppColors.secondaryRed,
                              onChanged: _saving
                                  ? null
                                  : (value) => _setDirectionForAll(
                                      'outgoing',
                                      value ?? !_allOutgoingEnabled,
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      for (var i = 0; i < supportedProviders.length; i++) ...[
                        _ProviderTableRow(
                          provider: supportedProviders[i],
                          incomingEnabled:
                              _providerDirections[supportedProviders[i].id]
                                  ?.contains('incoming') ??
                              false,
                          outgoingEnabled:
                              _providerDirections[supportedProviders[i].id]
                                  ?.contains('outgoing') ??
                              false,
                          saving: _saving,
                          onToggleIncoming: (value) => _toggleProviderDirection(
                            supportedProviders[i].id,
                            'incoming',
                            value,
                          ),
                          onToggleOutgoing: (value) => _toggleProviderDirection(
                            supportedProviders[i].id,
                            'outgoing',
                            value,
                          ),
                        ),
                        if (i < supportedProviders.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
                ),
                if (_saving) ...[
                  const SizedBox(height: 6),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.paleBlue,
                    border: Border.all(color: _line),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    l10n.settingsPrivacyNote,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
    );
  }
}

class _HeaderCheckColumn extends StatelessWidget {
  const _HeaderCheckColumn({
    required this.label,
    required this.tooltip,
    required this.value,
    required this.activeColor,
    required this.onChanged,
  });

  final String label;
  final String tooltip;
  final bool? value;
  final Color activeColor;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 58,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            Checkbox(
              value: value,
              tristate: true,
              activeColor: activeColor,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProviderTableRow extends StatelessWidget {
  const _ProviderTableRow({
    required this.provider,
    required this.incomingEnabled,
    required this.outgoingEnabled,
    required this.saving,
    required this.onToggleIncoming,
    required this.onToggleOutgoing,
  });

  final SupportedProvider provider;
  final bool incomingEnabled;
  final bool outgoingEnabled;
  final bool saving;
  final ValueChanged<bool> onToggleIncoming;
  final ValueChanged<bool> onToggleOutgoing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  provider.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  provider.senderIds.join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 58,
            child: Center(
              child: Checkbox(
                key: ValueKey('incoming_${provider.id}'),
                value: incomingEnabled,
                activeColor: _primaryBlue,
                visualDensity: VisualDensity.compact,
                onChanged: saving
                    ? null
                    : (value) => onToggleIncoming(value ?? false),
              ),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 58,
            child: Center(
              child: Checkbox(
                key: ValueKey('outgoing_${provider.id}'),
                value: outgoingEnabled,
                activeColor: AppColors.secondaryRed,
                visualDensity: VisualDensity.compact,
                onChanged: saving
                    ? null
                    : (value) => onToggleOutgoing(value ?? false),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
