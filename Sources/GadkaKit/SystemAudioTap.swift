import AVFoundation
import CoreMedia
import Foundation
import ScreenCaptureKit

public enum SystemAudioError: Error, LocalizedError {
  case noDisplay
  case notAuthorized
  case startFailed(String)

  public var errorDescription: String? {
    switch self {
    case .noDisplay:
      return "Brak dostępnego ekranu do przechwycenia dźwięku systemowego."
    case .notAuthorized:
      return "Brak zgody na Nagrywanie ekranu — dodaj gadkę w Ustawienia → Prywatność → Nagrywanie ekranu."
    case .startFailed(let d):
      return "Nie udało się wystartować przechwytywania dźwięku systemowego: \(d)"
    }
  }
}

/// Łapie CAŁY dźwięk systemowy (Meet, Zoom, telefon przez Continuity) przez
/// ScreenCaptureKit. Ścieżka "Rozmówca". Wymaga zgody na Nagrywanie ekranu
/// (sam obraz jest minimalny i ignorowany — bierzemy tylko audio).
public final class SystemAudioTap: NSObject, SCStreamOutput, SCStreamDelegate {
  private var stream: SCStream?
  private var file: AVAudioFile?
  private let ioQueue = DispatchQueue(label: "com.heyneuron.gadka.sck.audio")
  private var outputURL: URL?
  private(set) public var isRecording = false

  public override init() { super.init() }

  /// Startuje przechwytywanie do `url`. Zwraca host-time startu do wyrównania ścieżek.
  @discardableResult
  public func start(writingTo url: URL) async throws -> CFAbsoluteTime {
    // Wymusza prompt/weryfikację uprawnienia Nagrywania ekranu.
    let content: SCShareableContent
    do {
      content = try await SCShareableContent.excludingDesktopWindows(
        false, onScreenWindowsOnly: false)
    } catch {
      throw SystemAudioError.notAuthorized
    }
    guard let display = content.displays.first else {
      throw SystemAudioError.noDisplay
    }

    self.outputURL = url

    let filter = SCContentFilter(display: display, excludingWindows: [])
    let config = SCStreamConfiguration()
    config.capturesAudio = true
    config.excludesCurrentProcessAudio = true  // nie łap własnego dźwięku gadki
    config.sampleRate = 48_000
    config.channelCount = 2
    // Obraz jest wymagany przez SCK, ale nie interesuje nas — minimalizujemy.
    config.width = 2
    config.height = 2
    config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
    config.queueDepth = 6

    let newStream = SCStream(filter: filter, configuration: config, delegate: self)
    try newStream.addStreamOutput(self, type: .audio, sampleHandlerQueue: ioQueue)
    self.stream = newStream

    do {
      try await newStream.startCapture()
    } catch {
      cleanup()
      throw SystemAudioError.startFailed(error.localizedDescription)
    }

    isRecording = true
    return CFAbsoluteTimeGetCurrent()
  }

  public func stop() {
    guard isRecording else { return }
    isRecording = false
    let s = stream
    stream = nil
    // startCapture/stopCapture są async; zatrzymujemy best-effort.
    Task { try? await s?.stopCapture() }
    // Domknij plik po opróżnieniu kolejki audio.
    ioQueue.sync { self.file = nil }
  }

  private func cleanup() {
    stream = nil
    ioQueue.sync { self.file = nil }
  }

  // MARK: - SCStreamOutput

  public func stream(
    _ stream: SCStream,
    didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard type == .audio, sampleBuffer.isValid,
      let formatDesc = sampleBuffer.formatDescription
    else { return }

    let fmt = AVAudioFormat(cmAudioFormatDescription: formatDesc)

    // Leniwe otwarcie pliku w formacie pierwszego bufora audio.
    if file == nil, let url = outputURL {
      file = try? AVAudioFile(forWriting: url, settings: fmt.settings)
    }
    guard let file else { return }

    let frames = CMSampleBufferGetNumSamples(sampleBuffer)
    guard frames > 0,
      let pcm = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(frames))
    else { return }
    pcm.frameLength = AVAudioFrameCount(frames)

    let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(
      sampleBuffer, at: 0, frameCount: Int32(frames), into: pcm.mutableAudioBufferList)
    guard status == noErr else { return }

    try? file.write(from: pcm)
  }

  // MARK: - SCStreamDelegate

  public func stream(_ stream: SCStream, didStopWithError error: Error) {
    ioQueue.sync { self.file = nil }
    isRecording = false
  }
}
