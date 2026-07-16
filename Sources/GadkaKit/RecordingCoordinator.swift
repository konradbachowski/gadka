import Foundation

public struct RecordingResult: Sendable {
  public let folder: URL
  public let transcriptMarkdown: URL
  public let lines: [TranscriptLine]
}

/// Orkiestruje jedno nagranie: start obu ścieżek → stop → transkrypcja → scalenie → zapis.
public final class RecordingCoordinator {
  private let mic = MicRecorder()
  private let system = SystemAudioTap()
  private var folder: URL?
  private var micURL: URL?
  private var systemURL: URL?
  private var micStart: CFAbsoluteTime = 0
  private var systemStart: CFAbsoluteTime = 0

  public private(set) var config: GadkaConfig
  public private(set) var isRecording = false
  /// Ostrzeżenie gdy ścieżka systemowa nie ruszyła (np. brak uprawnień) — mic dalej działa.
  public private(set) var systemTapWarning: String?

  public init(config: GadkaConfig) {
    self.config = config
  }

  public func updateConfig(_ config: GadkaConfig) {
    self.config = config
  }

  // MARK: - Recording

  public func startRecording() async throws {
    let stamp = Self.folderStamp()
    let dir = config.outputRoot.appendingPathComponent(stamp, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    folder = dir
    systemTapWarning = nil

    let micFile = dir.appendingPathComponent("mic.wav")
    let sysFile = dir.appendingPathComponent("system.wav")
    micURL = micFile
    systemURL = sysFile

    // Mikrofon jest kluczowy — jego błąd przerywa. Tap systemowy jest best-effort:
    // gdy nie ruszy (uprawnienia), nagrywamy przynajmniej "Ja".
    micStart = try mic.start(writingTo: micFile)
    do {
      systemStart = try await system.start(writingTo: sysFile)
    } catch {
      systemStart = 0
      systemURL = nil
      systemTapWarning = error.localizedDescription
    }

    isRecording = true
  }

  /// Zatrzymuje nagranie i uruchamia pipeline transkrypcji (synchronicznie — wołaj z tła).
  public func stopAndTranscribe() throws -> RecordingResult {
    mic.stop()
    system.stop()
    isRecording = false

    guard let dir = folder, let micFile = micURL else {
      throw TranscribeError.toolMissing("brak folderu nagrania")
    }

    let transcriber = Transcriber(config: config)

    // Wspólny t=0 = wcześniejszy z dwóch startów. Offset każdej ścieżki w ms.
    let base = systemURL != nil ? min(micStart, systemStart) : micStart
    let micOffsetMs = Int(((micStart - base) * 1000).rounded())
    let sysOffsetMs = systemURL != nil ? Int(((systemStart - base) * 1000).rounded()) : 0

    // Mikrofon jest kluczowy — jego błąd przerywa.
    let micSegments = try transcriber.transcribe(audioAt: micFile, workDir: dir)

    // Ścieżka systemowa best-effort: błąd/pustka nie może zabić transkrypcji mica.
    var systemSegments: [WhisperSegment] = []
    if let sysFile = systemURL {
      do {
        systemSegments = try transcriber.transcribe(audioAt: sysFile, workDir: dir)
        if systemSegments.isEmpty {
          systemTapWarning =
            "Ścieżka Rozmówca pusta — podczas nagrania nie leciał żaden dźwięk systemowy "
            + "(albo tap go nie złapał). Sam mikrofon zapisany."
        }
      } catch {
        systemTapWarning = "Nie udało się przetworzyć dźwięku systemowego: \(error.localizedDescription)"
      }
    }

    let lines = TranscriptMerger.merge(
      mic: micSegments,
      system: systemSegments,
      micStartOffsetMs: micOffsetMs,
      systemStartOffsetMs: sysOffsetMs)

    let title = "Rozmowa \(dir.lastPathComponent)"
    let md = TranscriptMerger.markdown(lines, title: title)
    let mdURL = dir.appendingPathComponent("transkrypcja.md")
    try md.write(to: mdURL, atomically: true, encoding: .utf8)

    return RecordingResult(folder: dir, transcriptMarkdown: mdURL, lines: lines)
  }

  private static func folderStamp() -> String {
    let df = DateFormatter()
    df.dateFormat = "yyyy-MM-dd_HH-mm-ss"
    df.locale = Locale(identifier: "en_US_POSIX")
    return df.string(from: Date())
  }
}
