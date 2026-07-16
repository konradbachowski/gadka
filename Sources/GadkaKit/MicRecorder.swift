import AVFoundation
import Foundation

/// Nagrywa mikrofon do pliku WAV przez AVAudioEngine. Ścieżka "Ja".
public final class MicRecorder {
  private let engine = AVAudioEngine()
  private var file: AVAudioFile?
  private(set) public var isRecording = false

  public init() {}

  /// Rozpoczyna nagrywanie do `url`. Zwraca host-time startu (CFAbsoluteTime) do wyrównania ścieżek.
  @discardableResult
  public func start(writingTo url: URL) throws -> CFAbsoluteTime {
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)

    let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
    self.file = audioFile

    input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
      guard let self, let file = self.file else { return }
      try? file.write(from: buffer)
    }

    engine.prepare()
    try engine.start()
    isRecording = true
    return CFAbsoluteTimeGetCurrent()
  }

  public func stop() {
    guard isRecording else { return }
    engine.inputNode.removeTap(onBus: 0)
    engine.stop()
    file = nil
    isRecording = false
  }
}
