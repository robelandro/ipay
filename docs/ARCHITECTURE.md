# Architecture

iPay Live is an offline-first Flutter Android app that listens for Ethiopian bank/wallet SMS notifications, parses unambiguous transfers on-device, displays them live in portrait or landscape, and supports user-triggered historical inbox scans.

## High-level data flow

```text
Live path:
  Android SMS_RECEIVED broadcast
    -> SmsReceiver (sender + per-provider direction + negative-phrase pre-filter)
    -> SharedPreferences pending queue (app-private, max 300 items, SHA-256 dedup key)
    -> EventChannel ("et.ipay.live/sms_events")
    -> LiveDisplayScreen._processSms()
    -> TransactionParser (Dart, per-provider incoming/outgoing rules)
    -> TransactionRepository.ingestLive()
    -> SQLite ("ipay_local.db", scoped to active live_session)
    -> Riverpod stream -> LiveDisplayScreen (normal or focus mode)

Historical path:
  User selects date range in SmsAnalysisScreen
    -> MethodChannel.queryInbox (READ_SMS, date-filtered, enabled sender IDs, max 5,000)
    -> TransactionRepository.analyzeHistoricalBatch()
    -> TransactionParser
    -> SQLite batch insert (session_id = NULL, dedup via UNIQUE source_key)
    -> Result summary UI
```

## Module layout

### Android / Kotlin (`android/app/src/main/kotlin/com/nfta/ipay/`)
- **`ProviderCatalog.kt`**: Maps provider IDs (`cbe`, `cbe_birr`, `awash`, `zamzam`, `telebirr`, `mpesa`, `boa`) to known SMS sender aliases (including short code `127` for telebirr). Must stay in sync with `lib/core/sms/supported_provider.dart`.
- **`SmsReceiver.kt`**: `BroadcastReceiver` for `SMS_RECEIVED`. Checks `listening_enabled`, validates sender and per-provider directions, skips ignored phrases (OTPs, PIN errors, ATM vouchers, request-to-pay, failed transfers, promos), computes a SHA-256 `source_key`, queues the message in app-private `SharedPreferences`, and forwards it to Flutter via `MainActivity.publishSms()`.
- **`MainActivity.kt`**: Hosts the `MethodChannel` and `EventChannel`, manages runtime permissions (`RECEIVE_SMS`, `READ_SMS`), `FLAG_KEEP_SCREEN_ON`, battery optimization status/exemption intents, pending queue reads/acks, date-limited inbox queries on a background executor, and persistent settings.

### Flutter / Dart (`lib/`)
- **`main.dart` / `app/app.dart` / `app/providers.dart`**: App bootstrap, Material 3 theme (`Atkinson Hyperlegible`), splash screen transition, and Riverpod providers (`databaseProvider`, `smsBridgeProvider`, `providerDirectionsProvider`, `enabledProviderIdsProvider`, `enabledDirectionsProvider`, `transactionRepositoryProvider`, `transactionsProvider`, `dailySummaryProvider`).
- **`core/sms/supported_provider.dart`**: Dart mirror of `ProviderCatalog.kt`.
- **`core/platform/sms_bridge.dart`**: Typed wrapper around the Kotlin `MethodChannel` and `EventChannel`.
- **`core/database/app_database.dart`**: SQLite v2 persistence and change notification stream.
- **`core/models/`**: `IncomingSms` (platform payload) and `InboxScanResult` (batch + truncation flag).
- **`core/theme/app_colors.dart`**: Shared color palette.
- **`features/transactions/domain/`**: `ParsedTransaction`, `TransactionDirection`, and `TransactionParser`.
- **`features/transactions/data/transaction_repository.dart`**: Coordinates parsing, session assignment, single live inserts, and batched historical imports.
- **`features/live_display/presentation/live_display_screen.dart`**:
  - Live slideshow card pager (rotates every 6 seconds when active, shows up to 12 latest transactions from the active session).
  - **Pause / Resume** freezes the visible card snapshot while continuing to record incoming SMS to SQLite.
  - **New session** drains pending messages into the current session, closes it, and opens a fresh active session while preserving history.
  - **Focus mode** reduces chrome and displays a compact **Session received** total and incoming payment count alongside the transaction slide.
  - Battery optimization banner on listening state (with shortcut to request unrestricted background activity).
- **`features/settings/presentation/settings_screen.dart`**: Focus mode toggle and a **per-provider Incoming/Outgoing table** with row-level checkboxes, column header toggles (all incoming / all outgoing), and **Enable all** / **Disable all** actions.
- **`features/history/presentation/sms_analysis_screen.dart`**: Date-range inbox scanner displaying scanned, recognized, newly saved, already saved, ignored counts, incoming total, and truncation notices.
- **`features/sessions/presentation/session_history_screen.dart`**: Lists saved live sessions with totals and opens per-session transaction details (with copyable session ID).
- **`features/splash/presentation/animated_splash_screen.dart`**: Startup splash animation.

## Platform channel contract

### MethodChannel: `et.ipay.live/sms`
| Method | Purpose |
| --- | --- |
| `hasReceivePermission` / `requestReceivePermission` | Check/request `RECEIVE_SMS` (used for live mode). |
| `hasReadPermission` / `requestReadPermission` | Check/request `READ_SMS` (used only for historical analysis). |
| `isListeningEnabled` / `setListeningEnabled` | Persist live listening state. |
| `setDisplayAwake` | Toggle `FLAG_KEEP_SCREEN_ON` while live screen is visible. |
| `isFocusModeEnabled` / `setFocusModeEnabled` | Persist focus mode toggle. |
| `isSlideshowPaused` / `setSlideshowPaused` | Persist slideshow pause/resume state. |
| `isBatteryOptimizationIgnored` / `requestBatteryOptimizationExemption` | Inspect/request exemption from Android Doze/battery limits. |
| `getProviderDirections` / `setProviderDirections` | Read/write per-provider `Map<String, List<String>>` direction settings (`incoming`, `outgoing`). |
| `getEnabledProviders` / `setEnabledProviders` | Backward-compatible derived provider allow-list. |
| `getEnabledDirections` / `setEnabledDirections` | Backward-compatible union of enabled directions. |
| `getPendingMessages` / `acknowledgeMessages` | Drain and acknowledge app-private pending live SMS queue. |
| `queryInbox` | Query `content://sms/inbox` by date range and enabled sender IDs (cap: 5,000). |

### EventChannel: `et.ipay.live/sms_events`
Streams live SMS maps `{key, sender, body, receivedAtMillis, subscriptionId}` to Dart while listening.

## Persistence

### SQLite (`ipay_local.db`, schema v2)
- **`transactions`**:
  - `id` (PK autoincrement)
  - `source_key` (`TEXT UNIQUE` — SHA-256 of `sender|receivedAtMillis|body`, prevents duplicate imports)
  - `provider`, `sender`, `currency` (`ETB`)
  - `amount_minor` (`INTEGER > 0`, ETB minor units / santim)
  - `direction` (`incoming` | `outgoing`)
  - `received_at_millis` (`INTEGER`, indexed descending)
  - `reference` (optional parsed transaction ref / txn ID)
  - `subscription_id` (optional SIM slot ID)
  - `session_id` (nullable; set for live transactions, `NULL` for historical imports; indexed with `received_at_millis`)
- **`live_sessions`**:
  - `id` (`TEXT PK`, `<startedAtMillis>-<hex>`)
  - `started_at_millis` (`INTEGER`)
  - `ended_at_millis` (`INTEGER`, `NULL` for the active session)

### SharedPreferences (`ipay_sms_preferences`)
- `listening_enabled` (`Boolean`)
- `focus_mode_enabled` (`Boolean`)
- `slideshow_paused` (`Boolean`)
- `provider_directions` (`String` JSON object mapping provider ID -> array of directions, e.g. `{"cbe":["incoming"],"telebirr":["incoming","outgoing"]}`). Defaults to `incoming` for all providers and migrates automatically from legacy `enabled_providers` / `enabled_directions`.
- `enabled_providers` / `enabled_directions` (kept in sync as derived legacy mirrors).
- `pending_messages` (`String` JSON array, capped at 300 items).

## Provider parser contract

- Sender aliases are duplicated in Dart (`supported_provider.dart`) and Kotlin (`ProviderCatalog.kt`); keep them in sync.
- Parse a transaction only when provider, amount (`ETB`, `Birr`, `Br.`, or `ብር`), and direction are unambiguous and permitted by that provider's enabled direction set.
- Both Kotlin (`SmsReceiver`) and Dart (`TransactionParser`) apply negative guards to ignore OTPs, PIN errors, ATM voucher / secret code notices, request-to-pay prompts, lottery messages, failed/insufficient balance notices, and promotional texts.
- Raw SMS bodies are parsed in memory and never stored in SQLite. Pending live messages are held temporarily in app-private storage until Dart acknowledges them.
- Android app backup is disabled (`android:allowBackup="false"`).

## Fixtures and testing

- Real device exports belong **only** in gitignored `tmp/`. Never commit raw SMS bodies, phone numbers, account numbers, references, or names.
- Redacted structural templates live in `docs/sms_fixtures/redacted_device_templates.json`.
- Unit tests (`test/transaction_parser_test.dart`) verify positive incoming/outgoing parsing, per-provider direction filtering, negative guards, and unknown-sender rejection.
- Widget tests (`test/widget_test.dart`) verify portrait/landscape layouts, pause/resume & new session controls, focus mode session totals, and the settings provider table.

## Permissions and platform constraints

- `RECEIVE_SMS` is requested when the user starts live listening.
- `READ_SMS` is requested only when the user runs historical inbox analysis.
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` helps reduce OEM background throttling (on Huawei/EMUI devices, users may also need to enable Auto-launch and Run in background manually).
- `FLAG_KEEP_SCREEN_ON` applies only while the live activity is visible.
- SMS permissions are sensitive and may restrict app-store distribution; confirm policy and legal requirements before publishing binaries.
