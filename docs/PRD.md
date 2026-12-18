# PocketFlow Studio
Guardrails version: 12 · Last gate run: 07.12.2026 · State: released

## Purpose and users

Mac users can dictate into the active app and take meeting notes using local speech models. PocketFlow Studio is an independently maintained BetterWispr fork. Source is public. The fork currently builds from source.

## Scope and non-goals

Dictation, history, meeting detection, call-end stopping and opt-in meeting access for MCP clients are available. Combining dictation history with PocketFlow on iOS is planned. Storage, consent and conflict resolution for shared history are open.

## Exposure

The desktop app runs on the user's Mac. Its optional meeting connector uses a local stdio process. The app does not host a public meeting service.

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

The remaining moderate advisory reaches `@hono/node-server@1.19.18` through the Alchemy development dependency and `@prisma/dev@0.20.0`. The latter pins adapter 1.x. Its first patched version for this advisory is 2.1.3. Recheck when Alchemy accepts a compatible Prisma update. The Worker serves the static output, and the production dependency audit excludes this path. [GHSA-rmxm-3fg6-px4f](https://github.com/advisories/GHSA-rmxm-3fg6-px4f)

## Deviations from the guardrails

The fork has no published Studio update feed yet. The update key exists and builds carry its public half (`Resources/SparklePublicKey`); `NOTARIZE=0` release builds for the maintainer's own Macs are signed with Apple Development, not Developer ID, and are not notarized. See [releasing](releasing.md). The first published release waits for the gate.

## Release gate

| Row | Applies | Status | Evidence | Date |
|---|---|---|---|---|
| G1 Secrets | yes | open | Gitleaks scanned all local Git refs with `gitleaks git --log-opts=--all --redact`. Its one match is a host/model fixture in `SpeedTechniqueTests.swift`. API keys use the device-only Keychain. Release log and screenshot review remains open. | 07.12.2026 |
| G2 Client boundary | yes | open | Gitleaks found no key patterns in the debug and release executable strings or built web assets. Speech destination and redirect tests passed. Users supply credentials to the native client. Direct paid-provider calls still need review against the server-side key rule. | 07.12.2026 |
| G3 Input and business rules | yes | open | Synthetic tests passed for malformed JSON-RPC, unsupported methods, media URLs and speech destinations. `MCPServer.serveStandardIO` reads a whole line before parsing with no input-size bound. | 07.12.2026 |
| G4 Identity and access | yes | open | The stdio smoke test refused access with Connected apps off. A second opted-in synthetic home could not read the first home’s meeting by ID. Both processes ran under one OS account. A separate-account filesystem access check remains. | 07.12.2026 |
| G5 Rate limits and budgets | yes | open | Local recognition costs zero. Users supply optional provider accounts. The Claude request cap covers one route. There is no verified cumulative spend or burst limit across paid routes. | 07.12.2026 |
| G6 AI | yes | open | `APINotesModel` decodes the completion and rejects empty text. The Claude route defines a USD 1.00 request cap for any-sign-in mode. Cross-provider request caps, usage accounting and untrusted-transcript checks remain open. | 07.12.2026 |
| G7 Exposure | yes | open | The debug and release MCP executables passed the stdio smoke test with networking denied. Speech connections require HTTPS outside loopback and refuse redirects. `YTDLP.failure` includes the helper’s last error text in the displayed error. Its redaction remains unverified. | 07.12.2026 |
| G8 Data | yes | open | `scripts/mcp-smoke.py` restored synthetic meeting files into a fresh home and checked the returned transcript and file bytes. Sync conflict and corrupt-file tests passed. A two-Mac restore including media transcripts and a full-run log review remain open. | 07.12.2026 |
| G9 Dependencies | yes | open | The pnpm results and remaining development advisory are recorded above. OSV returned no matches for the five commit SHAs in `Package.resolved`. Binary payloads are outside that query. The weekly checker reports six missing npm locks for this pnpm workspace and does not audit it. Weekly pnpm coverage remains open. | 07.12.2026 |
| G10 Public repository | yes | open | The public GitHub API reports private vulnerability reporting disabled. The fork lacks `SECURITY.md` and a verified pre-publication check for private material in files and history. | 07.12.2026 |
| G11 Version | yes | done | `VERSION` reads 0.1.6. `scripts/build-app.sh` writes it to both bundle version fields, About reads the short version, and `CHANGELOG.md` includes 0.1.6. The stubbed release check exercised packaging for both architectures. | 07.12.2026 |
| G12 Design | yes | open | The historical dark-mode meeting check in [testing](testing.md) covers one native flow. Current light/dark, keyboard focus, minimum window size and sidebar checks remain open. | 07.12.2026 |
| G13 README and repo page | yes | open | README covers source installation, features and privacy. The public fork has a description and license, zero topics, an upstream homepage and seven tags with zero fork releases. Current fictional-data screenshots and a fresh-install walkthrough remain open. | 07.12.2026 |
| G14 In-app updates | yes | open | Sparkle key-match and mismatch cases passed with stub tools. The public fork lists zero releases. The signed older-to-newer install, relaunch and data-preservation check in [releasing](releasing.md) remains open. | 07.12.2026 |

## Waivers

None.

## Open points

- Verify an installed update using the fork's release key.
- Decide how iPhone and Mac users opt in to shared history and delete entries on both devices.
