import 'package:flutter/services.dart';

import '../models/inbox_scan_result.dart';
import '../models/incoming_sms.dart';

class SmsBridge {
  static const _methods = MethodChannel('et.ipay.live/sms');
  static const _events = EventChannel('et.ipay.live/sms_events');

  Stream<IncomingSms> get incomingMessages =>
      _events.receiveBroadcastStream().map(
        (event) => IncomingSms.fromPlatformMap(
          Map<Object?, Object?>.from(event as Map),
        ),
      );

  Future<bool> hasReceivePermission() async {
    return await _methods.invokeMethod<bool>('hasReceivePermission') ?? false;
  }

  Future<bool> requestReceivePermission() async {
    return await _methods.invokeMethod<bool>('requestReceivePermission') ??
        false;
  }

  Future<bool> hasReadPermission() async {
    return await _methods.invokeMethod<bool>('hasReadPermission') ?? false;
  }

  Future<bool> requestReadPermission() async {
    return await _methods.invokeMethod<bool>('requestReadPermission') ?? false;
  }

  Future<bool> isListeningEnabled() async {
    return await _methods.invokeMethod<bool>('isListeningEnabled') ?? false;
  }

  Future<void> setListeningEnabled(bool enabled) {
    return _methods.invokeMethod<void>('setListeningEnabled', enabled);
  }

  Future<void> setDisplayAwake(bool enabled) {
    return _methods.invokeMethod<void>('setDisplayAwake', enabled);
  }

  Future<bool> isFocusModeEnabled() async {
    return await _methods.invokeMethod<bool>('isFocusModeEnabled') ?? false;
  }

  Future<void> setFocusModeEnabled(bool enabled) {
    return _methods.invokeMethod<void>('setFocusModeEnabled', enabled);
  }

  Future<bool> isSlideshowPaused() async {
    return await _methods.invokeMethod<bool>('isSlideshowPaused') ?? false;
  }

  Future<void> setSlideshowPaused(bool paused) {
    return _methods.invokeMethod<void>('setSlideshowPaused', paused);
  }

  Future<bool> isPaymentSoundEnabled() async {
    return await _methods.invokeMethod<bool>('isPaymentSoundEnabled') ?? false;
  }

  Future<void> setPaymentSoundEnabled(bool enabled) {
    return _methods.invokeMethod<void>('setPaymentSoundEnabled', enabled);
  }

  Future<void> playPaymentSound() {
    return _methods.invokeMethod<void>('playPaymentSound');
  }

  Future<void> speakPayment(String text, {String languageCode = 'en'}) {
    return _methods.invokeMethod<void>('speakPayment', {
      'text': text,
      'language': languageCode,
    });
  }

  Future<String> getAppLanguage() async {
    return await _methods.invokeMethod<String>('getAppLanguage') ?? 'en';
  }

  Future<void> setAppLanguage(String languageCode) {
    return _methods.invokeMethod<void>('setAppLanguage', languageCode);
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    return await _methods.invokeMethod<bool>('isBatteryOptimizationIgnored') ??
        false;
  }

  Future<bool> requestBatteryOptimizationExemption() async {
    return await _methods.invokeMethod<bool>(
          'requestBatteryOptimizationExemption',
        ) ??
        false;
  }

  Future<Set<String>> getEnabledProviderIds() async {
    final ids = await _methods.invokeListMethod<String>('getEnabledProviders');
    return (ids ?? const <String>[]).toSet();
  }

  Future<void> setEnabledProviderIds(Set<String> ids) {
    return _methods.invokeMethod<void>('setEnabledProviders', ids.toList());
  }

  Future<Set<String>> getEnabledDirections() async {
    final directions = await _methods.invokeListMethod<String>(
      'getEnabledDirections',
    );
    return (directions ?? const <String>['incoming']).toSet();
  }

  Future<void> setEnabledDirections(Set<String> directions) {
    return _methods.invokeMethod<void>(
      'setEnabledDirections',
      directions.toList(),
    );
  }

  Future<Map<String, Set<String>>> getProviderDirections() async {
    final raw = await _methods.invokeMapMethod<String, Object?>(
      'getProviderDirections',
    );
    if (raw == null) return const {};
    return raw.map((key, value) {
      final list = (value as List<Object?>? ?? const [])
          .whereType<String>()
          .toSet();
      return MapEntry(key, list);
    });
  }

  Future<void> setProviderDirections(
    Map<String, Set<String>> providerDirections,
  ) {
    final payload = providerDirections.map(
      (key, value) => MapEntry(key, value.toList()),
    );
    return _methods.invokeMethod<void>('setProviderDirections', payload);
  }

  Future<List<IncomingSms>> getPendingMessages() async {
    final pending = await _methods.invokeListMethod<Object?>(
      'getPendingMessages',
    );
    return (pending ?? const <Object?>[])
        .map(
          (event) => IncomingSms.fromPlatformMap(
            Map<Object?, Object?>.from(event! as Map),
          ),
        )
        .toList(growable: false);
  }

  Future<void> acknowledgeMessages(Iterable<String> keys) {
    return _methods.invokeMethod<void>('acknowledgeMessages', keys.toList());
  }

  Future<InboxScanResult> queryInbox({
    required int startMillis,
    required int endMillisExclusive,
    required Set<String> providerIds,
  }) async {
    final result = await _methods
        .invokeMapMethod<String, Object?>('queryInbox', {
          'startMillis': startMillis,
          'endMillisExclusive': endMillisExclusive,
          'providerIds': providerIds.toList(),
        });
    final rawMessages = result?['messages'] as List<Object?>? ?? const [];
    return InboxScanResult(
      messages: rawMessages
          .map(
            (message) => IncomingSms.fromPlatformMap(
              Map<Object?, Object?>.from(message! as Map),
            ),
          )
          .toList(growable: false),
      truncated: result?['truncated'] as bool? ?? false,
    );
  }
}
