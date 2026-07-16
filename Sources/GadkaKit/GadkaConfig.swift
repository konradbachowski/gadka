import Foundation

/// Konfiguracja ścieżek i preferencji. Zasada: env override → zapis usera → sensowny default.
/// Zero sztywnych ścieżek w kodzie wywołań.
public struct GadkaConfig: Sendable {
  public var whisperBinary: URL
  public var ffmpegBinary: URL
  public var modelPath: URL
  public var language: String
  public var outputRoot: URL
  public var cleanAudio: Bool

  public init(
    whisperBinary: URL,
    ffmpegBinary: URL,
    modelPath: URL,
    language: String,
    outputRoot: URL,
    cleanAudio: Bool
  ) {
    self.whisperBinary = whisperBinary
    self.ffmpegBinary = ffmpegBinary
    self.modelPath = modelPath
    self.language = language
    self.outputRoot = outputRoot
    self.cleanAudio = cleanAudio
  }

  // MARK: - Discovery

  private static let fm = FileManager.default

  /// Pierwsza istniejąca ścieżka z listy, albo pierwsza jako fallback.
  private static func firstExisting(_ candidates: [String], fallback: String) -> URL {
    for c in candidates where fm.fileExists(atPath: c) {
      return URL(fileURLWithPath: c)
    }
    return URL(fileURLWithPath: fallback)
  }

  private static func env(_ key: String) -> String? {
    guard let v = ProcessInfo.processInfo.environment[key], !v.isEmpty else { return nil }
    return v
  }

  public static func discoverWhisper() -> URL {
    if let e = env("GADKA_WHISPER") { return URL(fileURLWithPath: e) }
    return firstExisting(
      ["/opt/homebrew/bin/whisper-cli", "/usr/local/bin/whisper-cli"],
      fallback: "/opt/homebrew/bin/whisper-cli")
  }

  public static func discoverFFmpeg() -> URL {
    if let e = env("GADKA_FFMPEG") { return URL(fileURLWithPath: e) }
    return firstExisting(
      ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"],
      fallback: "/opt/homebrew/bin/ffmpeg")
  }

  /// Szuka gotowego modelu whisper na dysku (własny katalog → znane apki).
  /// Nie zależymy trwale od cudzych folderów — `ensureModelInSupport()` kopiuje go do siebie.
  public static func discoverModel() -> URL {
    if let e = env("GADKA_MODEL") { return URL(fileURLWithPath: e) }
    let home = fm.homeDirectoryForCurrentUser.path
    let candidates = [
      "\(supportDir().path)/ggml-large-v3-turbo.bin",
      "\(home)/Library/Application Support/WhisperScript/models/ggml-large-v3-turbo.bin",
      "\(home)/Library/Application Support/com.pais.handy/models/ggml-large-v3-turbo.bin",
      "\(home)/Library/Application Support/WhisperScript/models/ggml-large-v3.bin",
    ]
    return firstExisting(candidates, fallback: candidates[0])
  }

  public static func supportDir() -> URL {
    let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return base.appendingPathComponent("gadka/models", isDirectory: true)
  }

  public static func defaultOutputRoot() -> URL {
    if let e = env("GADKA_OUTPUT") { return URL(fileURLWithPath: e) }
    return fm.homeDirectoryForCurrentUser
      .appendingPathComponent("Recordings/gadka", isDirectory: true)
  }

  /// Domyślna konfiguracja z auto-detekcją.
  public static func resolved(
    language: String = "pl",
    cleanAudio: Bool = false
  ) -> GadkaConfig {
    GadkaConfig(
      whisperBinary: discoverWhisper(),
      ffmpegBinary: discoverFFmpeg(),
      modelPath: discoverModel(),
      language: language,
      outputRoot: defaultOutputRoot(),
      cleanAudio: cleanAudio
    )
  }
}
