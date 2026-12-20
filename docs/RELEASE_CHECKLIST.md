# Pre-release checklist

- [x] Replace `com.example.ipay` with a reverse-domain application ID controlled by the publisher (`com.nfta.ipay`).
- [ ] Replace the copyright-holder placeholder in `LICENSE`.
- [ ] Configure a monitored private security contact in `SECURITY.md`.
- [ ] Review SMS `RECEIVE_SMS` and `READ_SMS` policy for the intended distribution channel; the current app is for local device testing.
- [ ] Test permission grant/denial, process restart, live pause/resume/new-session, inbox date limits, and database migration on supported Android versions.
- [ ] Validate each provider's current message templates against synthetic/redacted fixtures. Unknown direction must stay untracked.
- [ ] Confirm backup, local retention, and device-lock behavior on the target phone.
- [ ] Replace debug signing with publisher-owned release signing and protect keys outside the repository.
- [ ] Review the user-facing privacy policy and clearly state that SMS notices are not bank verification.
