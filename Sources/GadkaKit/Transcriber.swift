import Foundation

public enum TranscribeError: Error, LocalizedError {
  case toolMissing(String)
  case processFailed(tool: String, code: Int32, stderr: String)

  public var errorDescription: String? {
    switch self {
    case .toolMissing(let path):
      return "Brak narzędzia: \(path). Zainstaluj (brew) albo ustaw ścieżkę w Ustawieniach."
    case .processFailed(let tool, let code, let stderr):
      return "\(tool) zakończył się kodem \(code): \(stderr)"
    }
  }
}

/// Odpala ffmpeg (konwersja) + whisper-cli (transkrypcja) jako podprocesy.
public struct Transcriber {
  let config: GadkaConfig

  public init(config: GadkaConfig) {
    self.config = config
  }

  /// Transkrybuje pojedynczy plik audio → lista segmentów.
  /// 1. ffmpeg: dowolny input → 16 kHz mono WAV (format wymagany przez whisper.cpp).
  /// 2. whisper-cli -oj → JSON z offsetami w ms.
  public func transcribe(audioAt input: URL, workDir: URL) throws -> [WhisperSegment] {
    let fm = FileManager.default
    guard fm.fileExists(atPath: config.ffmpegBinary.path) else {
      throw TranscribeError.toolMissing(config.ffmpegBinary.path)
    }
    guard fm.fileExists(atPath: config.whisperBinary.path) else {
      throw TranscribeError.toolMissing(config.whisperBinary.path)
    }
    guard fm.fileExists(atPath: config.modelPath.path) else {
      throw TranscribeError.toolMissing(config.modelPath.path)
    }

    let base = input.deletingPathExtension().lastPathComponent
    let wav16 = workDir.appendingPathComponent("\(base)_16k.wav")

    // Pusty/uszkodzony wejściowy plik (np. tap systemowy nic nie złapał) nie może
    // wywrócić transkrypcji — traktujemy jako brak segmentów.
    guard hasAudio(input) else { return [] }

    try runFFmpeg(input: input, output: wav16)

    // Cisza po konwersji = brak sensownego audio → pomiń whisper.
    guard hasAudio(wav16) else { return [] }

    // whisper zapisuje JSON obok, pod ścieżką -of + ".json"
    let jsonBase = workDir.appendingPathComponent("\(base)_out")
    try runWhisper(input: wav16, outputBase: jsonBase)

    let jsonURL = jsonBase.appendingPathExtension("json")
    // whisper czasem nie zapisuje JSON dla samej ciszy — brak pliku = pusto, nie błąd.
    guard FileManager.default.fileExists(atPath: jsonURL.path) else { return [] }
    return try WhisperJSON.parse(fileAt: jsonURL)
  }

  /// Czy plik audio zawiera realny dźwięk? WAV = nagłówek (~44 B); sama cisza to
  /// kilkadziesiąt–kilkaset bajtów. Próg ~4 KB odsiewa "pusty" tap systemowy.
  private func hasAudio(_ url: URL) -> Bool {
    guard
      let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
      let size = attrs[.size] as? Int
    else { return false }
    return size > 4096
  }

  private func runFFmpeg(input: URL, output: URL) throws {
    var args = ["-y", "-i", input.path]
    if config.cleanAudio {
      // Lekkie czyszczenie mowy przed ASR (highpass + gate + delikatny denoise + loudnorm).
      args += ["-af", "highpass=f=80,afftdn=nf=-25,dynaudnorm=f=200"]
    }
    args += ["-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", output.path]
    try run(config.ffmpegBinary, args, tool: "ffmpeg")
  }

  private func runWhisper(input: URL, outputBase: URL) throws {
    let threads = String(max(4, ProcessInfo.processInfo.activeProcessorCount - 2))
    let args = [
      "-m", config.modelPath.path,
      "-f", input.path,
      "-l", config.language,
      "-t", threads,
      "-oj",
      "-of", outputBase.path,
    ]
    try run(config.whisperBinary, args, tool: "whisper-cli")
  }

  private func run(_ executable: URL, _ args: [String], tool: String) throws {
    let process = Process()
    process.executableURL = executable
    process.arguments = args

    let errPipe = Pipe()
    process.standardError = errPipe
    process.standardOutput = Pipe()  // wycisz stdout whisper (leci też transkrypcja)

    try process.run()
    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()

    if process.terminationStatus != 0 {
      let stderr = String(data: errData, encoding: .utf8) ?? ""
      throw TranscribeError.processFailed(
        tool: tool,
        code: process.terminationStatus,
        stderr: String(stderr.suffix(500)))
    }
  }
}
