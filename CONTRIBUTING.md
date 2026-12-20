# Contributing to iPay Live

Thanks for helping improve iPay Live. Contributions should keep the app offline-first, privacy-conscious, and clear that SMS notifications are not bank-side verification.

## Before opening an issue

- Search existing issues first.
- Include device model, Android version, Flutter version, and a concise reproduction.
- Never attach an unredacted SMS, screenshot, phone number, account number, balance, transaction reference, OTP, or personal name.
- For a provider-format issue, create a synthetic or carefully redacted fixture in `docs/sms_fixtures/` and explain which fields were generalized.

## Development

1. Install Flutter stable and Android SDK.
2. Run `flutter pub get`.
3. Run `flutter analyze` and `flutter test`.
4. For an Android device, run `flutter run -d <device-id>`.

Keep provider matching in `lib/features/transactions/domain/transaction_parser.dart` and keep sender aliases in sync between `lib/core/sms/supported_provider.dart` and `android/app/src/main/kotlin/com/nfta/ipay/ProviderCatalog.kt`.

## Pull requests

- Keep each change focused and explain the user-visible behavior.
- Add parser fixtures and tests for new SMS formats. Verify both incoming and outgoing direction; do not infer direction from an amount alone.
- Add or update migration code when changing the SQLite schema.
- Test portrait and landscape layouts when changing UI.
- Do not commit generated build output, signing keys, private exports, or raw SMS data.
- Update documentation for permission, privacy, and provider behavior changes.
