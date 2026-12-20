# Privacy notes for developers

- Live listening requires Android `RECEIVE_SMS`; the user starts it from the app.
- Inbox analysis requires `READ_SMS`; it is requested only after the user chooses a date range and starts a scan.
- The inbox query is limited to that range and enabled sender IDs, and is capped at 5,000 rows per scan.
- The original body is needed transiently to parse a message. The transaction database stores parsed fields and a source hash, not the original body. Pending live messages are temporarily held in app-private preferences until acknowledged.
- Android app backup is disabled. The app has no configured backend and does not upload SMS or transaction data.
- Do not add raw inbox exports, OTPs, names, phone numbers, balances, account numbers, or transaction references to GitHub. Use synthetic/redacted fixtures only.

This is an implementation note, not a legal privacy policy. Add an appropriate user-facing policy and review local law and app-store rules before distribution.
