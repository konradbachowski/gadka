# gadka

> macOS menu bar app: one click records your mic + system audio, stop = fully local transcription split by speaker (You / Other), powered by `whisper.cpp`. Docs below are in Polish.

Menu-barowa apka na macOS: **jeden klik = nagrywa mikrofon + dźwięk systemowy, stop = lokalna transkrypcja z podziałem na rozmówców** (Ja / Rozmówca).

Łapie całe wyjście systemowe — Google Meet, Zoom, telefon przez Continuity/Handoff — bez BlackHole (ScreenCaptureKit, macOS 15+). Transkrypcja leci w 100% lokalnie przez `whisper.cpp`.

Dźwięk systemowy jest łapiony przez ScreenCaptureKit, więc przy pierwszym nagraniu macOS poprosi o zgodę na **Nagrywanie ekranu** (bierzemy tylko audio, obraz jest ignorowany).

## Jak działa podział rozmówców (track-based)

Nagrywane są **dwie osobne ścieżki**:

- **mikrofon** → etykieta **„Ja"**
- **dźwięk systemowy** (druga strona) → etykieta **„Rozmówca"**

Każda ścieżka jest transkrybowana osobno, a segmenty scalane chronologicznie po czasie. Zero ML/diaryzacji — deterministyczne i szybkie, idealne do rozmów 1-na-1. (Cały Meet z kilkoma osobami trafi pod jedną etykietę „Rozmówca".)

## Wymagania

Wszystko już zwykle jest na dev-Macu (auto-wykrywane):

- macOS 15+ (Apple Silicon)
- `whisper-cli` — `brew install whisper-cpp`
- `ffmpeg` — `brew install ffmpeg`
- model whisper `ggml-large-v3-turbo.bin` (auto-detekcja; patrz niżej)

## Build i uruchomienie

```bash
make app        # zbuduj podpisany .app do Products/
make install    # zbuduj + skopiuj do /Applications + uruchom
```

> `make run` (SPM) służy tylko do szybkiego dev-a. Uprawnienia audio (mikrofon,
> nagrywanie dźwięku) działają poprawnie **wyłącznie w podpisanym `.app`** — do
> realnego nagrywania użyj `make app` / `make install`.

Przy pierwszym nagraniu macOS zapyta o dostęp do **mikrofonu** i **nagrywania ekranu** (ScreenCaptureKit używa go do dźwięku systemowego) — zaakceptuj oba.

## Wynik

Każde nagranie ląduje w `~/Recordings/gadka/<data_godzina>/`:

- `mic.wav`, `system.wav` — surowe ścieżki
- `transkrypcja.md` — scalona transkrypcja `[mm:ss] Ja:` / `[mm:ss] Rozmówca:`

Przycisk „Otwórz folder" w menu otwiera ostatnie nagranie.

## Konfiguracja (zero hardkodu)

Ścieżki i model są auto-wykrywane, ale nadpiszesz je zmiennymi środowiskowymi:

| Zmienna | Co ustawia | Default |
|---|---|---|
| `GADKA_WHISPER` | binarka whisper-cli | `/opt/homebrew/bin/whisper-cli` |
| `GADKA_FFMPEG` | binarka ffmpeg | `/opt/homebrew/bin/ffmpeg` |
| `GADKA_MODEL` | plik modelu `.bin` | auto (turbo → large-v3) |
| `GADKA_OUTPUT` | folder nagrań | `~/Recordings/gadka` |

Model auto-detekcja szuka `ggml-large-v3-turbo.bin` kolejno w: własnym
`~/Library/Application Support/gadka/models/`, potem w folderach WhisperScript i
Handy (jeśli masz te apki), na końcu `ggml-large-v3.bin`.

W **Ustawieniach** (menu → ⚙️) zmienisz język (PL/EN/auto) i włączysz czyszczenie
głosu przed transkrypcją (wolniej, ale czyściej przy szumie).

## Architektura

- `GadkaKit` — logika bez UI (testowalna):
  - `MicRecorder` — AVAudioEngine → `mic.wav`
  - `SystemAudioTap` — ScreenCaptureKit (tylko audio) → `system.wav`
  - `Transcriber` — ffmpeg (16 kHz mono) + whisper-cli (`-oj`)
  - `WhisperJSON` / `TranscriptMerger` — parsing + scalanie Ja/Rozmówca
  - `RecordingCoordinator` — spina całość, wyrównuje ścieżki po host-time startu
- `Gadka` — SwiftUI menu bar (`MenuBarExtra`), `RecorderStore` jako view-model

```bash
swift test      # testy mergera + parsera JSON
```

## Uwaga prawna

Narzędzie do **Twoich** rozmów. Nagrywanie cudzych rozmów bywa prawnie
ograniczone — informuj rozmówcę / uzyskaj zgodę.
