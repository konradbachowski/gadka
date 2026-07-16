import AppKit
import Foundation
import GadkaKit
import SwiftUI

/// Stan UI + most do RecordingCoordinator. Ciężka robota (transkrypcja) leci w tle.
@MainActor
final class RecorderStore: ObservableObject {
  enum Phase: Equatable {
    case idle
    case recording
    case transcribing
    case done(lines: Int)
    case error(String)
  }

  @Published var phase: Phase = .idle
  @Published var elapsed: TimeInterval = 0
  @Published var lastResultFolder: URL?
  @Published var lastPreview: String = ""
  @Published var warning: String?

  // Ustawienia (zapisywane w UserDefaults, z sensownymi defaultami).
  @AppStorage("gadka.language") var language: String = "pl"
  @AppStorage("gadka.cleanAudio") var cleanAudio: Bool = false

  private var coordinator: RecordingCoordinator?
  private var timer: Timer?
  private var startedAt: Date?

  var isRecording: Bool { phase == .recording }

  var menuSymbol: String {
    switch phase {
    case .recording: return "record.circle.fill"
    case .transcribing: return "waveform.circle"
    default: return "mic.circle"
    }
  }

  var statusLine: String {
    switch phase {
    case .idle: return "Gotowe do nagrywania"
    case .recording: return "Nagrywam… \(Self.clock(elapsed))"
    case .transcribing: return "Transkrybuję…"
    case .done(let n): return "Gotowe — \(n) replik"
    case .error(let e): return e
    }
  }

  // MARK: - Actions

  func toggleRecording() {
    switch phase {
    case .recording: stop()
    case .idle, .done, .error: start()
    case .transcribing: break  // zajęte
    }
  }

  private func makeConfig() -> GadkaConfig {
    GadkaConfig.resolved(language: language, cleanAudio: cleanAudio)
  }

  private func start() {
    let coord = RecordingCoordinator(config: makeConfig())
    coordinator = coord
    phase = .transcribing  // krótki stan "startuję…" nim ruszy async capture
    Task { @MainActor in
      do {
        try await coord.startRecording()
        self.warning = coord.systemTapWarning
        self.startedAt = Date()
        self.elapsed = 0
        self.phase = .recording
        self.timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
          Task { @MainActor in
            guard let self, let s = self.startedAt else { return }
            self.elapsed = Date().timeIntervalSince(s)
          }
        }
      } catch {
        self.phase = .error(error.localizedDescription)
      }
    }
  }

  private func stop() {
    timer?.invalidate()
    timer = nil
    guard let coord = coordinator else { return }
    phase = .transcribing

    Task.detached(priority: .userInitiated) {
      do {
        let result = try coord.stopAndTranscribe()
        let warn = coord.systemTapWarning
        await MainActor.run {
          self.lastResultFolder = result.folder
          self.lastPreview = TranscriptMerger.plainText(result.lines)
          self.warning = warn
          self.phase = .done(lines: result.lines.count)
        }
      } catch {
        await MainActor.run {
          self.phase = .error(error.localizedDescription)
        }
      }
    }
  }

  func openLastFolder() {
    guard let folder = lastResultFolder else { return }
    NSWorkspace.shared.open(folder)
  }

  // MARK: - Helpers

  static func clock(_ t: TimeInterval) -> String {
    let s = Int(t)
    return String(format: "%02d:%02d", s / 60, s % 60)
  }
}
