# iPay Live

Offline-first Flutter Android app (`com.nfta.ipay`) for a taxi, café, or shop phone that displays supported payment SMS notices as they arrive. It supports **English and Amharic**, optional **spoken payment alerts**, local session history, and date-filtered inbox analysis.

> **An SMS is not bank-side verification.** Sender IDs and message content can be spoofed or delayed. Confirm important payments through the bank or wallet's own channel.

## Features

- **Live display & controls**: Shows incoming and outgoing transfer notices in a portrait/landscape-aware slideshow with **Pause**, **Resume**, and **New session** controls. A new session starts a clean live feed without deleting history.
- **Focus mode**: Reduces on-screen detail while showing the active session's **received total** and **payment count** above the live transaction card.
- **English & Amharic (`en` / `am`)**: Full UI translation with a one-tap language switch icon on the live display top bar and a selector in **Settings** (persisted locally).
- **Read payment aloud (disabled by default)**: Uses Android's built-in offline `TextToSpeech` engine to announce new live payment amounts and providers in English or Amharic (falls back cleanly to English speech or a notification chime if the Amharic voice pack isn't installed). Includes a **Test voice** button in Settings and a one-tap mute/unmute icon on the live display. Triggers only on newly inserted live payments.
- **Per-provider direction table**: Enable or disable **Incoming** and **Outgoing** tracking independently for each bank/wallet in **Settings**, with column header toggles and **Enable all / Disable all** buttons.
- **Auto-hiding battery banner**: Confirms unrestricted background battery access and automatically hides after 5 seconds (the warning stays visible if battery optimization is re-enabled).
- **Date-filtered inbox analysis**: User-triggered scan with a summary of scanned, recognized, newly saved, already saved, and ignored messages, imported into local SQLite.
- **No backend or remote upload**: Original SMS bodies are not stored in the transaction table.

### Provider support

Recognizes sender IDs for:
- **CBE** (`CBE`)
- **CBE Birr** (`CBEBirr`) — including `Br.` credits and completed ATM withdrawals
- **Awash Bank** (`Awash Bank`) — reversals, transfers, and successful payments
- **ZamZam Bank** (`ZamZam Bank`) — incoming credits and outgoing debits
- **telebirr** (`telebirr`, **`127`**) — English and Amharic (including `ልከዋል`)
- **M-PESA** (`MPESA`, `M-PESA`, `MPESA Info`, `M-PESA Info`, `Mpesa Info`, `Safaricom`, `SAFARICOM`)
- **Bank of Abyssinia** (`BOA`, `Bank of Abyssinia`, `Abyssinia Bank`, `Abissiniya Bank`)

Parsing requires an unambiguous amount (`ETB`, `Birr`, `Br.`, or `ብር`) and direction cue. OTPs, PIN errors, ATM voucher / secret code notices, `Request to Pay` prompts, lottery notices, failed/insufficient balance messages, and promotions are ignored. Generalized, redacted examples live in [`docs/sms_fixtures/`](docs/sms_fixtures/).

## Build and run

Requirements: Flutter stable (`3.50+` / Dart `3.14+`), Android SDK, and an Android phone with a SIM that receives the supported SMS.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device-id>
```

### Release APKs (optimized & signed)

Release builds enable R8 code shrinking, resource shrinking, Dart obfuscation, and per-ABI splitting:

```sh
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
```

Release signing reads from `app-sign/key.properties` when present (see [`app-sign/README.md`](app-sign/README.md)); otherwise it falls back to debug signing. Private keystores and passwords are gitignored — back them up securely outside this repository.

Automated release builds are configured in [`.github/workflows/release.yml`](.github/workflows/release.yml) for `v*` tags and manual `workflow_dispatch` runs, attaching split APKs and `.sha256` checksums to workflow artifacts and GitHub Releases.

To regenerate launcher icons after changing branding assets:

```sh
dart run flutter_launcher_icons
```

## Permissions and device behavior

- `RECEIVE_SMS` is requested when the user starts live listening.
- `READ_SMS` is requested only when the user runs historical inbox analysis. The scan is restricted to the selected date range and enabled sender IDs, with a 5,000-message safety cap.
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` helps reduce background throttling; on Huawei/EMUI devices, also enable Auto-launch and Run in background manually.
- The display is kept awake while the live screen is open and enabled. Android does not guarantee that an app can wake or turn on the display while in the background.
- SMS permissions are sensitive and app-store policies may restrict distribution. Confirm applicable policy and legal requirements before publishing.

## Privacy and fixtures

Transaction records are kept in the app's local SQLite database. Raw SMS bodies are processed in memory and held only temporarily in the app-private pending queue for live delivery; they are not written to transaction history. Android app backup is disabled. Never commit raw device exports, unredacted messages, or signing keystores (`.gitignore` excludes `tmp/` and signing secrets).

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), and [docs/PRIVACY.md](docs/PRIVACY.md). Include tests for parser changes and keep sender aliases in sync between Dart and Kotlin.

## License

MIT. The copyright-holder placeholder in [`LICENSE`](LICENSE) must be replaced before publication.
