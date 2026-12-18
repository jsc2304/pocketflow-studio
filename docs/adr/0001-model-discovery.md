# Signed model announcements

Accepted 2026-12-18.

## Context

New speech checkpoints may need a different decoder, tokenizer, runtime or macOS version. A model listing alone cannot establish compatibility.

## Decision

Keep provider code and the installable catalog in the app. Use a separate signed bulletin for discovery. Release packaging signs the bytes of `Resources/models.json` with the Studio Sparkle account and produces `models.signed.json`. Increment the revision for each change. Each checkpoint gets a stable ID and can name the checkpoint it replaces.

The app fetches at most 64 KiB from the fixed GitHub release asset, verifies the Ed25519 signature with the bundled public key and rejects revisions below the last verified one. Cached metadata is verified again before display. A failed check preserves the built-in catalog and previous verified entries.

## Consequences

The bulletin can announce a new model but cannot introduce executable code, installation URLs or new network providers. Unknown IDs require a Studio update. Downloads and activation remain explicit. Older checkpoints stay installed. Users can opt into a weekly check on launch or activation. No background service runs while Studio is closed.
