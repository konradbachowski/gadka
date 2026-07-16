import Foundation
import Testing

@testable import GadkaKit

/// Integracja z prawdziwymi binarkami (ffmpeg + whisper-cli). Opt-in, bo wolne
/// (ładuje model) i wymaga narzędzi. Uruchom:
///   GADKA_INTEGRATION=1 GADKA_MODEL=<sciezka do .bin> swift test
@Suite(
  "Pipeline (integracja)",
  .enabled(if: ProcessInfo.processInfo.environment["GADKA_INTEGRATION"] == "1"))
struct PipelineIntegrationTests {

  @Test("ffmpeg + whisper-cli transkrybuje wygenerowane audio")
  func transcribesGeneratedAudio() throws {
    let tmp = FileManager.default.temporaryDirectory
      .appendingPathComponent("gadka-itest-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    // Wygeneruj mowę przez `say` (ścieżka "mic").
    let aiff = tmp.appendingPathComponent("mic.aiff")
    let say = Process()
    say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
    say.arguments = ["-o", aiff.path, "To jest test transkrypcji z narzędzia gadka."]
    try say.run()
    say.waitUntilExit()
    #expect(FileManager.default.fileExists(atPath: aiff.path))

    let config = GadkaConfig.resolved(language: "pl")
    let transcriber = Transcriber(config: config)
    let segments = try transcriber.transcribe(audioAt: aiff, workDir: tmp)

    // Oczekujemy niepustej transkrypcji z sensownymi offsetami.
    #expect(!segments.isEmpty)
    let full = segments.map(\.text).joined(separator: " ").lowercased()
    #expect(full.contains("test") || full.contains("transkryp"))

    // Scal jako pojedynczą ścieżkę mica → linie z etykietą "Ja".
    let lines = TranscriptMerger.merge(mic: segments, system: [])
    #expect(lines.allSatisfy { $0.speaker == .me })
    print("INTEGRACJA transkrypcja:", TranscriptMerger.plainText(lines))
  }
}
