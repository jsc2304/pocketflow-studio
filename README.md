# PocketFlow Studio

Dictate into the active Mac app and take meeting notes locally.

PocketFlow Studio is an independent fork of [BetterWispr](https://github.com/opennookorg/betterwispr). Hold **⌥ Space**, speak and release to type. For calls, the notetaker can stop when the call app releases its audio.

- Compare local recognizers using the same recording.
- Search dictation history or export meeting notes.
- Use Cohere Transcribe 2 with language detection on macOS 15 or later.

With Xcode, Swift 6.2 or newer and macOS 14 or newer, build from source:

```sh
git clone https://github.com/jsc2304/pocketflow-studio.git
cd pocketflow-studio
./scripts/run.sh
```

![Studio showing a fictional recent dictation](docs/assets/studio-home.png)

All screenshots use fictional data. [Apache-2.0 license](LICENSE) · [Questions and bugs](https://github.com/jsc2304/pocketflow-studio/issues)

## Features

- **Dictate anywhere** with hold-to-talk or toggle, on a shortcut you choose.
- **Dictate and format** (**fn ⌃**) shapes English text for the app: an email, a Slack message, a plain AI prompt. Uses Claude Code, Codex, an API connection or Ollama.
- **Clean up selected text** in any app with your cleanup provider.
- **On-device models**: Parakeet (English, Japanese, 25 European languages), Whisper (about 100 languages), Cohere Transcribe (14 languages, macOS 15+) and Apple speech.
- **Vocabulary and corrections**: fix a word once and it's spelled right next time.
- **Voice commands** such as "comma", "new line" and "scratch that".
- **Meeting notes** without a bot: live transcript, on-device speaker labels, summaries, and Ask with cited answers.
- **Calendar**: see your Mac's calendars, join calls and take notes in one click. Read-only.
- **Transcribe files and links** to timestamped text or Markdown.
- **Send to Claude** and **Send keys** press Return (or your key) after pasting. Off by default.
- **Connected apps** let MCP apps like Claude and Cursor read your meetings. Off by default, read-only.
- **Bring your own model**: Sarvam AI, Smallest AI or any OpenAI-compatible endpoint.

## Keyboard and recording

Press **⌘,** for Settings or **⌘/** for the shortcut guide. The Go menu lists the dashboard commands.

| Shortcut | Action |
| --- | --- |
| ⌘1 through ⌘9 | Home, Insights, Notetaker, Calendar, Transcribe, History, Models, Vocabulary and Style, in order |
| ⌘F | Search Settings, History, Models, Vocabulary or the meeting list |
| ⇧⌘M | Switch between available local speech models |
| ⇧⌘C | Copy the latest dictation |
| ⇧⌘N | Start or stop meeting notes |

In **Settings → Shortcut**, configure push-to-talk and hands-free triggers, including modifier combinations or mouse side buttons. Double-tap Fn is optional. Using Fn by itself can take over the globe key from macOS.

Dictations stop and transcribe after 30 minutes by default. Choose 15, 30, 60 or 120 minutes in **Microphone and language**. The limit excludes meeting notes. The input meter runs during dictation. After a stalled input, Studio attempts to reconnect and preserves detected speech for retry if recovery fails.

In **After you speak**, choose whether to remove the final period. In **History**, right-click a dictation to translate with Apple Intelligence where available. **Clean now** asks before clearing history and failed recordings.

![Studio keyboard settings in dark mode](docs/assets/studio-settings.png)

## Speech models

Cohere Transcribe 2 Nano and Transcribe 2 support automatic language detection on macOS 15 and later. **Models → Compare Models…** runs two installed local models on one audio file. The side-by-side times include loading. Downloading from Models keeps the current selection until you choose **Use**.

**Check for New Models** reads signed announcements from the latest Studio release on GitHub. **Check weekly** is off by default. When enabled, Studio checks at launch or activation once seven days have elapsed. No audio, transcript or installed-model list accompanies the request. Until the first signed catalog is published, the app shows the built-in list and reports the unavailable feed. New engines require a Studio update.

![Studio local speech models in light mode](docs/assets/studio-models.png)

## Getting started

Requires macOS 14 or later. Apple Silicon recommended.

1. With macOS 14+, Xcode and Swift 6.2+ installed, run `./scripts/run.sh` from this checkout to build and open PocketFlow Studio.
2. Open it, follow the welcome guide and pick a model in **Models**.
3. Grant **Microphone** and **Accessibility** access.
4. Click into any text field, hold **⌥ Space**, speak and release.

If paste can't safely reach the app, the text is copied to your clipboard instead.

## Updating

For source builds, update your checkout and rebuild. The Studio public update feed is pending. A catalog check only retrieves announcements. Use **Check for Updates…** for signed app updates once the app feed is available.

## Privacy

- Settings, vocabulary and history are stored locally in `~/Library/Application Support/PocketFlow Studio/` (not encrypted). History can be turned off.
- Meeting notes and transcripts are one file per meeting in `Meetings/` and `Transcriptions/`. PocketFlow Studio does not sync them itself; to have them on several Macs, sync those two folders with a tool you control, such as Syncthing. New and changed meetings appear without a restart. A sync conflict copy is reported and left untouched.
- Built-in models use the network only when you download one. PocketFlow Studio never falls back to a cloud provider on its own.
- Meeting notes, cleanup and Ask use the selected model. The built-in Qwen model runs on the Mac. Choosing an external API, Claude Code or Codex can send meeting text, context and questions to that provider. Ollama runs through a local service whose configuration determines processing. Third-party account charges may apply.
- API keys are stored in the macOS Keychain. An external speech connection receives audio. External cleanup, meeting notes and Ask providers receive the selected text or meeting context needed for that request.
- When you turn on Connected apps, local MCP clients running under your macOS account can read saved meetings. A connected client controls how it uses the returned text.
- Codex subscription transcription uses an unofficial ChatGPT endpoint. See [setup](docs/codex-subscription.md).
- Audio is deleted after each recording. A failed dictation is kept for up to 7 days so you can retry it from History.

## Troubleshooting

- **Paste stopped working after an update**: remove and re-add PocketFlow Studio in System Settings → Privacy & Security → Accessibility.
- **Apple on-device model unavailable**: install Parakeet or Whisper instead.
- **First transcription is slow**: large models take time to load the first time.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security issues through the [private reporting guidance](SECURITY.md).

## License

[Apache-2.0](LICENSE). Third-party code and model weights keep their own terms.
