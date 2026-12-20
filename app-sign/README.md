# App Signing (`app-sign/`)

This directory holds everything needed to sign release APKs for `com.nfta.ipay`.

## Files
- `ipay-release.jks` — Private release keystore (**gitignored — back this up safely!**).
- `key.properties` — Credentials used by `android/app/build.gradle.kts` (**gitignored**).
- `ipay-release.jks.base64.txt` — Base64-encoded keystore for GitHub Actions (**gitignored**).
- `key.properties.example` — Safe template (committed).

## Back up your keystore
If you lose `ipay-release.jks` or its password, Android will reject updates signed with a different key. Store a secure encrypted backup outside this repo.

## GitHub Actions secrets
Add these four secrets under **Repository → Settings → Secrets and variables → Actions** so [.github/workflows/release.yml](../.github/workflows/release.yml) signs releases automatically:

1. `ANDROID_KEYSTORE_BASE64` — contents of `ipay-release.jks.base64.txt`
2. `ANDROID_KEYSTORE_PASSWORD` — `storePassword` from `key.properties`
3. `ANDROID_KEY_ALIAS` — `keyAlias` from `key.properties` (`ipay`)
4. `ANDROID_KEY_PASSWORD` — `keyPassword` from `key.properties`

If those secrets are not configured, the release workflow falls back to debug signing so manual/test builds still succeed.
