import Foundation

/// Scala dwie ścieżki (mikrofon = Ja, system = Rozmówca) w jedną chronologiczną
/// transkrypcję. Każda ścieżka ma własny offset startu (host-time), bo mikrofon
/// i tap systemowy nie ruszają idealnie w tej samej chwili — korygujemy to,
/// żeby kolejność replik była poprawna.
public enum TranscriptMerger {

  /// - Parameters:
  ///   - mic: segmenty ze ścieżki mikrofonu (offsety względem startu pliku mica).
  ///   - system: segmenty ze ścieżki systemowej.
  ///   - micStartOffsetMs: o ile ms START mica jest późniejszy niż wspólny t=0.
  ///   - systemStartOffsetMs: o ile ms START systemu jest późniejszy niż wspólny t=0.
  public static func merge(
    mic: [WhisperSegment],
    system: [WhisperSegment],
    micStartOffsetMs: Int = 0,
    systemStartOffsetMs: Int = 0
  ) -> [TranscriptLine] {
    var lines: [TranscriptLine] = []

    for s in mic {
      lines.append(
        TranscriptLine(
          speaker: .me,
          startMs: s.fromMs + micStartOffsetMs,
          endMs: s.toMs + micStartOffsetMs,
          text: s.text
        ))
    }
    for s in system {
      lines.append(
        TranscriptLine(
          speaker: .other,
          startMs: s.fromMs + systemStartOffsetMs,
          endMs: s.toMs + systemStartOffsetMs,
          text: s.text
        ))
    }

    // Stabilne sortowanie po czasie startu; przy remisie mówca .me przed .other,
    // żeby wynik był deterministyczny (ważne dla testów).
    lines.sort { a, b in
      if a.startMs != b.startMs { return a.startMs < b.startMs }
      return a.speaker == .me && b.speaker == .other
    }
    return lines
  }

  /// Render do czytelnego markdowna: `[mm:ss] Ja: …`.
  public static func markdown(_ lines: [TranscriptLine], title: String) -> String {
    var out = "# \(title)\n\n"
    for line in lines {
      out += "**[\(timestamp(line.startMs))] \(line.speaker.label):** \(line.text)\n\n"
    }
    return out
  }

  /// Wersja plain-text (bez markdowna).
  public static func plainText(_ lines: [TranscriptLine]) -> String {
    lines
      .map { "[\(timestamp($0.startMs))] \($0.speaker.label): \($0.text)" }
      .joined(separator: "\n")
  }

  static func timestamp(_ ms: Int) -> String {
    let totalSeconds = max(0, ms) / 1000
    let h = totalSeconds / 3600
    let m = (totalSeconds % 3600) / 60
    let s = totalSeconds % 60
    if h > 0 {
      return String(format: "%d:%02d:%02d", h, m, s)
    }
    return String(format: "%02d:%02d", m, s)
  }
}
