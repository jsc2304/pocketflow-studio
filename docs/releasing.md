# Releasing PocketFlow Studio

Sparkle handles the in-app update check, download, installation and relaunch. The feed is
`https://github.com/jsc2304/pocketflow-studio/releases/latest/download/appcast.xml` (`Resources/Info.plist`).
Updates are on only when the build carries `SUPublicEDKey`; `scripts/build-app.sh` adds it from
`Resources/SparklePublicKey` unless `SPARKLE_PUBLIC_KEY` is set (an empty value builds without updates).

## Keys

- The EdDSA update key belongs to the Sparkle account `pocketflow-studio`. Its private half lives only in the
  signing Mac's Keychain; back it up in the password manager. Never commit it.
- `generate_keys --account pocketflow-studio -p` prints the public key; it must equal `Resources/SparklePublicKey`.
  `scripts/release.sh` stops when they differ.
- The first `sign_update` on a Mac shows a Keychain prompt for the `pocketflow-studio` key; choose Always Allow. Until then `scripts/release.sh` waits at "Writing appcast".
- Losing the private key means installed copies cannot verify new updates; they then need one manual install
  of a build with a new key.

## Build a release

Distribution to other people uses Developer ID and notarization:

```sh
SIGNING_IDENTITY="Developer ID Application: …" make ship
```

For the maintainer's own Macs, without a Developer ID certificate:

```sh
NOTARIZE=0 SIGNING_IDENTITY="Apple Development: …" bash scripts/release.sh
```

This signs with the same stable identity as local builds, so microphone and Accessibility grants survive an
update. The DMGs are not notarized: a first manual install on another Mac needs the app opened once via
right-click → Open. Updates installed by Sparkle afterwards are verified by the EdDSA signature.

## Publish

A GitHub release is a release under the guardrails: run `~/projects/agent-config/product-standards/bin/check gate` first; it must
pass for the PRD's state. Then tag `v<VERSION>`, attach both DMGs, `models.signed.json` and `appcast.xml` from `release/`, use the
`CHANGELOG.md` section as notes, and mark the release as latest. Test each asset URL anonymously. Keep the signed appcast and installer URLs available when changing the latest release.

## Verify an update

Install an older signed build on a second Mac, choose Check for Updates, confirm the install and relaunch,
and check that meetings, settings and permissions are kept. Record both versions and the asset links under G14
in `docs/PRD.md`.
