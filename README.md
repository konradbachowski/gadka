# gadka

macOS menu bar app: **one click records your mic + system audio, stop = fully local transcription split by speaker** (You / Other).

It captures the entire system output — Google Meet, Zoom, a phone call via Continuity/Handoff — without BlackHole (ScreenCaptureKit, macOS 15+). Transcription runs 100% locally via `whisper.cpp`.

System audio is captured through ScreenCaptureKit, so on the first recording macOS asks for **Screen Recording** permission (we only take the audio, the video is ignored).

## How speaker splitting works (track-based)

Two **separate tracks** are recorded:

- **microphone** → labeled **"You"**
- **system audio** (the other side) → labeled **"Other"**

Each track is transcribed on its own, then segments are merged chronologically by time. No ML/diarization — deterministic and fast, ideal for 1-on-1 conversations. (A full Meet call with several people all lands under one "Other" label.)

## Requirements

Usually already present on a dev Mac (auto-detected):

- macOS 15+ (Apple Silicon)
- `whisper-cli` — `brew install whisper-cpp`
- `ffmpeg` — `brew install ffmpeg`
- whisper model `ggml-large-v3-turbo.bin` (auto-detected; see below)

## Build and run

```bash
make app        # build a signed .app into Products/
make install    # build + copy to /Applications + launch
```

> `make run` (SPM) is only for quick dev. Audio permissions (microphone,
> audio recording) work correctly **only in a signed `.app`** — for real
> recording use `make app` / `make install`.

On the first recording macOS asks for access to the **microphone** and **screen recording** (ScreenCaptureKit uses it for system audio) — accept both.

## Output

Every recording lands in `~/Recordings/gadka/<date_time>/`:

- `mic.wav`, `system.wav` — raw tracks
- `transkrypcja.md` — merged transcript `[mm:ss] You:` / `[mm:ss] Other:`

The "Open folder" button in the menu opens the latest recording.

## Configuration (zero hardcoding)

Paths and the model are auto-detected, but you can override them with environment
variables:

| Variable | Sets | Default |
|---|---|---|
| `GADKA_WHISPER` | whisper-cli binary | `/opt/homebrew/bin/whisper-cli` |
| `GADKA_FFMPEG` | ffmpeg binary | `/opt/homebrew/bin/ffmpeg` |
| `GADKA_MODEL` | model file `.bin` | auto (turbo → large-v3) |
| `GADKA_OUTPUT` | recordings folder | `~/Recordings/gadka` |

Model auto-detection looks for `ggml-large-v3-turbo.bin` in order: its own
`~/Library/Application Support/gadka/models/`, then the WhisperScript and Handy
folders (if you have those apps), finally `ggml-large-v3.bin`.

In **Settings** (menu → ⚙️) you can change the language (PL/EN/auto) and enable
voice cleanup before transcription (slower, but cleaner in noisy conditions).

## Architecture

- `GadkaKit` — logic without UI (testable):
  - `MicRecorder` — AVAudioEngine → `mic.wav`
  - `SystemAudioTap` — ScreenCaptureKit (audio only) → `system.wav`
  - `Transcriber` — ffmpeg (16 kHz mono) + whisper-cli (`-oj`)
  - `WhisperJSON` / `TranscriptMerger` — parsing + merging You/Other
  - `RecordingCoordinator` — ties it together, aligns tracks by start host-time
- `Gadka` — SwiftUI menu bar (`MenuBarExtra`), `RecorderStore` as the view-model

```bash
swift test      # merger + JSON parser tests
```

## Legal note

A tool for **your** conversations. Recording other people's conversations may be
legally restricted — inform the other party / get consent.

## License

MIT — see [LICENSE](LICENSE).
