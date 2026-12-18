# PocketFlow Studio
Guardrails version: 12 · Last gate run: 07.12.2026 · State: released

## Purpose and users

Mac users can dictate into the active app and take meeting notes using local speech models. PocketFlow Studio is an independently maintained BetterWispr fork. Source is public. The fork currently builds from source.

## Scope and non-goals

Dictation, history, meeting detection, call-end stopping and opt-in meeting access for MCP clients are available. Combining dictation history with PocketFlow on iOS is planned. Storage, consent and conflict resolution for shared history are open.

The dashboard supports keyboard navigation, searchable settings and manual local model comparison. Dictation has an independent duration limit. Translation in History uses Apple Intelligence. Downloading from Models leaves activation to the user.

## Exposure

The desktop app runs on the user's Mac. Its optional meeting connector uses a local stdio process. The app does not host a public meeting service. A manual or opt-in weekly check requests signed model metadata from GitHub without sending user content or model inventory. See [model discovery](adr/0001-model-discovery.md).

The inherited [web workspace](../betterwispr-frontend/README.md#production-website) builds the BetterWispr marketing site. Its Worker configuration serves static assets at `betterwispr.com`, and its download links point to the upstream BetterWispr releases. The Swift package and app packaging script do not include this workspace. On 07.12.2026 the live site linked upstream. The Studio fork's public GitHub API listed zero releases, deployments and Actions workflows, with Pages disabled. These records do not identify the commit deployed to the upstream domain or cover deployments made outside GitHub.

## Data

Settings, vocabulary, meeting notes and dictation history live in the user's Application Support directory. API connection keys use macOS Keychain. The [README](../README.md#privacy) describes optional external processing. The app transfers nothing between devices itself. Meeting notes and media transcripts are one JSON file per meeting in `Meetings/` and `Transcriptions/`, so a folder sync tool the user runs (for example Syncthing between their own Macs) can keep them on several Macs. The app reloads both folders when files change, keeps meetings it is recording or saving as they are in memory, and leaves sync conflict copies untouched and reported. Settings, history, `Voices.json` and `ask.json` are not meant to be synced.

## AI usage

Built-in speech recognition runs locally with zero provider spend. Users can select external transcription, cleanup or notes providers. Those providers' account limits and charges apply. The Claude Code meeting-notes route passes a USD 1.00 per-request cap when the user allows any sign-in. A cumulative budget across optional providers is missing. The fork does not publish a hosted AI service or supply a shared API key.

## Architecture and stack

SwiftUI and AppKit on macOS, a shared Swift core, local files and a read-only MCP endpoint. See [architecture](architecture.md) for the recording and transcription lifecycle.

## Dependency audit

Run `pnpm install --frozen-lockfile`, `pnpm audit --json` and `pnpm audit --prod --json` in `betterwispr-frontend/` with the declared pnpm 10.28.0. Counts reflect the registry advisories on 07.12.2026. The weekly audit commit `8b9bc56` and the fork's main commit `5ae628b` had identical web workspace contents and Swift pins.

| Revision | Scope | Low | Moderate | High | Critical | Audit exit |
|---|---|---:|---:|---:|---:|---:|
| `5ae628b` | Full | 7 | 64 | 19 | 1 | 1 |
| `5ae628b` | Production | 3 | 18 | 10 | 1 | 1 |
| `03d45fe` | Full | 0 | 1 | 0 | 0 | 1 |
| `03d45fe` | Production | 0 | 0 | 0 | 0 | 0 |

The compatible shadcn 4 update moves its own toolchain to ts-morph 28, minimatch 11 and Zod 4. Prisma and Chevrotain pin affected dependencies exactly, so the workspace overrides those pins. Frozen installation, `pnpm run build`, `pnpm run check-types` and `pnpm --filter web test` passed on both revisions. The site test checked 18 prerendered pages, the 404 page and download links.

The remaining moderate advisory reaches `@hono/node-server@1.19.18` through the Alchemy development dependency and `@prisma/dev@0.20.0`. The latter pins adapter 1.x. Its first patched version for this advisory is 2.1.3. A separate infrastructure migration is possible: published Alchemy 2.0.0-beta.88 drops the direct Prisma development dependency and requires Effect ~4.2.0. This workspace pins Effect and its platform adapters at 4.0.0. That migration needs its own build, type checks, audit and infrastructure compatibility review. The dependency patch retains the current scaffold. The Worker serves the static output, and the production dependency audit excludes this path. [GHSA-rmxm-3fg6-px4f](https://github.com/advisories/GHSA-rmxm-3fg6-px4f)

## Deviations from the guardrails

The fork has no published Studio update feed yet. The update key exists and builds carry its public half (`Resources/SparklePublicKey`); `NOTARIZE=0` release builds for the maintainer's own Macs are signed with Apple Development, not Developer ID, and are not notarized. See [releasing](releasing.md). The first published release waits for the gate.

## Release gate

| Row | Applies | Status | Evidence | Date |
|---|---|---|---|---|
| G1 Secrets | yes | open | The history filename check finds three tracked Varlock declarations named `.env.schema` under `betterwispr-frontend/apps/server`, `apps/web` and `packages/infra`. The rule permits only placeholder `.env.example` files. Gitleaks found no secret in local history after the reviewed test-tuple exception. Resolve the filename policy or migrate the declarations before closing G1. | 07.12.2026 |
| G2 Client boundary | yes | open | Gitleaks found no key patterns in the debug and release executable strings or built web assets. Speech destination and redirect tests passed. Users supply credentials to the native client. Direct paid-provider calls still need review against the server-side key rule. | 07.12.2026 |
| G3 Input and business rules | yes | done | The [MCP fixtures](../Tests/BetterWisprCoreTests/MCPServerTests.swift) check string/integer IDs, absent notification IDs, invalid ID types, initialize fields and negotiation for supported and newer clients. They cover the 64 KiB limit, recovery, tool parameter types and offsets. Independent review at `5abfecf` confirmed all seven applicable tool/argument combinations and the stdio smoke test. Omitted optional fields use their defaults. Explicit null values return field-specific errors. | 07.12.2026 |
| G4 Identity and access | yes | open | MCP refused reads with Connected apps off and denied a foreign meeting ID in a second opted-in synthetic home. The store test checked owner-only meeting files. Both fixtures ran under one OS account. A separate-account access check remains. | 07.12.2026 |
| G5 Rate limits and budgets | yes | open | Local recognition costs zero. Mock HTTP 429 and CLI budget rejections produced errors. The Claude any-sign-in route caps a request at USD 1.00. Cross-provider burst limits, a cumulative budget and the policy for calls whose price is unknown are undecided. | 07.12.2026 |
| G6 AI | yes | open | Simulated provider contracts exercised destination confirmation, source text in the user message, a distinct system instruction, no API tools, cancellation and rejection of quota, refusal, malformed, truncated and empty responses. Tests covered the 6,000-character notes chunk budget and bounded reduction rounds. Provider-wide output caps, spend accounting and unknown-cost policy remain open. | 07.12.2026 |
| G7 Exposure | yes | done | The generated executable passed the network-denied stdio smoke test. Ollama requests start at the fixed loopback API and use the same redirect-rejecting delegate as speech. A synthetic POST and mocked cross-host 307 reached only the loopback fixture and returned an HTTP status error. This verifies the app transport. The local daemon controls its own processing. | 07.12.2026 |
| G8 Data | yes | open | A synthetic backup of both `Meetings/` and `Transcriptions/` was restored and read back through both native view models, `MeetingModel` and `TranscriptionModel`. MCP restored the same transcript and preserved unreadable files byte-for-byte. The isolated suite exercised conflict handling. The 54-log-entry marker check belongs to the earlier run at `b236bbe`, whose build preceded the test sandbox. The corrected process-tree run did not repeat that log inspection. A restore between two physical Macs remains pending. | 07.12.2026 |
| G9 Dependencies | yes | open | The pnpm results and remaining development advisory are recorded above. OSV returned no matches for the five commit SHAs in `Package.resolved`. Binary payloads are outside that query. The weekly checker reports six missing npm locks for this pnpm workspace and does not audit it. Weekly pnpm coverage remains open. | 07.12.2026 |
| G10 Public repository | yes | open | [Private reporting](../SECURITY.md) documents how to check for a private channel. The last public GitHub check reported private reporting disabled. The staged content scan passed. The history publication check exits 1 on the three tracked schemas recorded in G1 despite a clean content scan. Human content review remains part of publication. | 07.12.2026 |
| G11 Version | yes | done | `VERSION` reads 0.1.6. `scripts/build-app.sh` writes it to both bundle version fields, About reads the short version, and `CHANGELOG.md` includes 0.1.6. The stubbed release check exercised packaging for both architectures. | 07.12.2026 |
| G12 Design | yes | open | The corrected isolated suite passed localized keyboard-label tests. Theme selection and the guarded-focus integration check were among its 29 opt-outs. The historical dark-mode meeting check in [testing](testing.md) covers one native flow. Current light/dark, keyboard traversal, minimum-window and sidebar acceptance remain open. | 07.12.2026 |
| G13 README and repo page | yes | open | README covers source installation, features and privacy. The public fork has a description and license, zero topics, an upstream homepage and seven tags with zero fork releases. Current fictional-data screenshots and a fresh-install walkthrough remain open. | 07.12.2026 |
| G14 In-app updates | yes | open | Sparkle key-match and mismatch cases passed with stub tools. The public fork lists zero releases. The signed older-to-newer install, relaunch and data-preservation check in [releasing](releasing.md) remains open. | 07.12.2026 |

The earlier native test run at `b236bbe` used simulated provider responses and an in-memory key store. Its build preceded the test sandbox and several tests registered system shortcuts. The 54 inspected product log entries and their marker check belong to that run.

At `c3d7f9e` on 07.12.2026 the corrected `make test` exited 0 using only prepared dependencies. Before compiling, a subprocess confirmed it could not read a same-user synthetic file outside the fixture. The build, Swift suite, executable MCP smoke test, localization, evaluator, stubbed release and publication filename checks then ran under the same sandbox. Swift Testing reported 592 tests in two suites and marked 29 as skipped: 27 macOS integration tests, the live provider test and interactive paste. The checks exercised no live Ollama or paid provider. The isolated native SwiftPM builder is deprecated on Swift 6.4; SwiftBuild linking was denied under this profile.

## Waivers

None.

## Open points

- Decide whether optional external connections keep using device-held user keys or require a service boundary. Define the paid-route budget period, amount, output cap and behavior when a provider cannot report cost.
- Enable a private reporting channel before inviting vulnerability reports.
- Verify an installed update using the fork's release key.
- Decide how iPhone and Mac users opt in to shared history and delete entries on both devices.
