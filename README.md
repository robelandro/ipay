# iPay Live

Flutter Android app for a taxi, café, or shop phone that displays supported payment SMS notices as they arrive. It also analyzes the inbox for a selected date range and stores recognized transaction fields locally.

> **An SMS is not bank-side verification.** Sender IDs and message content can be spoofed or delayed. Confirm important payments through the bank or wallet's own channel.

## Features

- Live listener with **Pause**, **Resume**, and **New session** controls. A new session starts a clean live feed without deleting history.
- Date-filtered inbox analysis, initiated by the user, with a result summary and local SQLite import.
- Settings to enable or disable provider senders and incoming/outgoing tracking. Incoming is enabled by default; outgoing is opt-in.
- Portrait/landscape-aware display with a short animated splash screen.
- No backend or remote upload is configured. Original SMS bodies are not stored in the transaction table.

### Provider support

The app recognizes sender IDs for CBE, CBE Birr, Awash Bank, ZamZam Bank, telebirr, M-PESA/Safaricom, and Bank of Abyssinia (BOA). Parsing requires a supported currency/amount pattern and an unambiguous incoming or outgoing cue. Unknown or ambiguous notices are ignored rather than displayed as confirmed receipts. The redacted device-derived examples are in [`docs/sms_fixtures/`](docs/sms_fixtures/).

Provider rules are based on a limited set of device examples, not official bank APIs. Add synthetic or carefully redacted fixtures and parser tests when extending them.

## Build and run

Requirements: Flutter stable, Android SDK, and an Android phone with a SIM that receives the supported SMS.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device-id>
```

To regenerate launcher icons after changing the branding assets:

```sh
dart run flutter_launcher_icons
```

## Permissions and device behavior

- `RECEIVE_SMS` is requested when the user starts live listening.
- `READ_SMS` is requested only when the user runs historical inbox analysis. The scan is restricted to the selected date range and enabled sender IDs, with a 5,000-message safety cap.
- The display is kept awake while the live screen is open and enabled. Android does not guarantee that an app can wake or turn on the display while in the background.
- SMS permissions are sensitive and app-store policies may restrict distribution. This project is currently intended for local device testing; confirm applicable policy and legal requirements before publishing.

## Privacy and fixtures

Transaction records are kept in the app's local SQLite database. Raw SMS bodies are processed in memory and held only temporarily in the app-private pending queue for live delivery; they are not written to transaction history. Android app backup is disabled. Never commit raw device exports or unredacted messages. `.gitignore` excludes local SMS export paths.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), and [docs/PRIVACY.md](docs/PRIVACY.md). Please include tests for parser changes and verify direction before adding a payment format.

## License

MIT. The copyright-holder placeholder in [`LICENSE`](LICENSE) must be replaced before publication.
