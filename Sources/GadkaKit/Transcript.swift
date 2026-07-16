import Foundation

/// Kto mówi w danym fragmencie. Track-based: mikrofon = ja, dźwięk systemowy = rozmówca.
public enum Speaker: String, Sendable, Codable {
  case me          // ścieżka mikrofonu
  case other       // ścieżka dźwięku systemowego (Meet / telefon / itp.)

  public var label: String {
    switch self {
    case .me: return "Ja"
    case .other: return "Rozmówca"
    }
  }
}

/// Pojedyncza replika w scalonej transkrypcji.
public struct TranscriptLine: Sendable, Equatable {
  public let speaker: Speaker
  /// Start względem początku nagrania, w milisekundach.
  public let startMs: Int
  /// Koniec względem początku nagrania, w milisekundach.
  public let endMs: Int
  public let text: String

  public init(speaker: Speaker, startMs: Int, endMs: Int, text: String) {
    self.speaker = speaker
    self.startMs = startMs
    self.endMs = endMs
    self.text = text
  }
}

/// Surowy segment zwrócony przez whisper-cli (offsety w ms względem startu PLIKU).
public struct WhisperSegment: Sendable, Equatable {
  public let fromMs: Int
  public let toMs: Int
  public let text: String

  public init(fromMs: Int, toMs: Int, text: String) {
    self.fromMs = fromMs
    self.toMs = toMs
    self.text = text
  }
}

public enum TranscriptError: Error, LocalizedError {
  case invalidJSON(String)

  public var errorDescription: String? {
    switch self {
    case .invalidJSON(let detail): return "Nieprawidłowy JSON whisper: \(detail)"
    }
  }
}

/// Parser wyjścia `whisper-cli -oj`. Interesują nas tylko `transcription[].offsets` + `text`.
public enum WhisperJSON {
  public static func parse(_ data: Data) throws -> [WhisperSegment] {
    guard
      let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    else {
      throw TranscriptError.invalidJSON("root nie jest obiektem")
    }
    guard let transcription = root["transcription"] as? [[String: Any]] else {
      // Brak segmentów = pusta transkrypcja (np. cisza na ścieżce). To nie błąd.
      return []
    }

    var out: [WhisperSegment] = []
    for seg in transcription {
      guard
        let offsets = seg["offsets"] as? [String: Any],
        let from = (offsets["from"] as? NSNumber)?.intValue,
        let to = (offsets["to"] as? NSNumber)?.intValue,
        let text = seg["text"] as? String
      else { continue }

      let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty { continue }
      out.append(WhisperSegment(fromMs: from, toMs: to, text: trimmed))
    }
    return out
  }

  public static func parse(fileAt url: URL) throws -> [WhisperSegment] {
    try parse(Data(contentsOf: url))
  }
}
