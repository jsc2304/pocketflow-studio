# PocketFlow Studio
Guardrails version: 11 · Last gate run: never · State: released

## Purpose and users

Mac users can dictate into the active app and take meeting notes using local speech models. PocketFlow Studio is an independently maintained BetterWispr fork. Source is public. The fork currently builds from source.

## Scope and non-goals

Dictation, history, meeting detection, call-end stopping and opt-in meeting access for MCP clients are available. Combining dictation history with PocketFlow on iOS is planned. Storage, consent and conflict resolution for shared history are open.

The dashboard supports keyboard navigation, searchable settings and manual local model comparison. Dictation has an independent duration limit. Translation in History uses Apple Intelligence. Downloading from Models leaves activation to the user.

## Exposure

The desktop app runs on the user's Mac. Its optional meeting connector uses a local stdio process. The app does not host a public meeting service. A manual or opt-in weekly check requests signed model metadata from GitHub without sending user content or model inventory. See [model discovery](adr/0001-model-discovery.md).

## Data

Settings, vocabulary, meeting notes and dictation history live in the user's Application Support directory. API connection keys use macOS Keychain. The [README](../README.md#privacy) describes optional external processing. The app transfers nothing between devices itself. Meeting notes and media transcripts are one JSON file per meeting in `Meetings/` and `Transcriptions/`, so a folder sync tool the user runs (for example Syncthing between their own Macs) can keep them on several Macs. The app reloads both folders when files change, keeps meetings it is recording or saving as they are in memory, and leaves sync conflict copies untouched and reported. Settings, history, `Voices.json` and `ask.json` are not meant to be synced.

## AI usage

Built-in speech recognition runs locally with zero provider spend. Users can select external transcription, cleanup or notes providers. Those providers' account limits and charges apply. The fork does not publish a hosted AI service or supply a shared API key.

## Architecture and stack

SwiftUI and AppKit on macOS, a shared Swift core, local files and a read-only MCP endpoint. See [architecture](architecture.md) for the recording and transcription lifecycle.

## Deviations from the guardrails

The fork has no published Studio update feed yet. The update key exists and builds carry its public half (`Resources/SparklePublicKey`); `NOTARIZE=0` release builds for the maintainer's own Macs are signed with Apple Development, not Developer ID, and are not notarized. See [releasing](releasing.md). The first published release waits for the gate.

## Release gate

| Row | Applies | Status | Evidence | Date |
|---|---|---|---|---|
| G1 Secrets | yes | open | | |
| G2 Client boundary | | open | | |
| G3 Input and business rules | | open | | |
| G4 Identity and access | | open | | |
| G5 Rate limits and budgets | | open | | |
| G6 AI | | open | | |
| G7 Exposure | | open | | |
| G8 Data | yes | open | Privacy and storage documented in README, including which folders a sync tool may replicate. Automated tests cover conflict copies, merge and folder watching. Exercise with two Macs pending. | 01.12.2026 |
| G9 Dependencies | | open | | |
| G10 Public repository | | open | | |
| G11 Version | yes | done | About reads the packaged version. VERSION and CHANGELOG.md are tracked. | 20.11.2026 |
| G12 Design | | open | | |
| G13 README and repo page | | open | | |
| G14 In-app updates | yes | open | Fork feed and signing configuration isolated. First signed update test pending. | 20.11.2026 |

## Waivers

None.

## Open points

- Verify an installed update using the fork's release key.
- Decide how iPhone and Mac users opt in to shared history and delete entries on both devices.
