# SMS fixtures

`redacted_device_templates.json` contains generalized examples from the owner's inbox. It intentionally excludes raw message bodies, exact dates, names, balances, account numbers, references, URLs, and phone numbers.

Tests should use synthetic SMS strings. For a real provider sample, replace every personal or financial value with a placeholder before adding it. Preserve only the words needed to exercise provider recognition, direction, currency, and amount parsing. If direction remains ambiguous after redaction, the parser should reject the sample rather than guess.
