import Foundation
import Testing

@testable import GadkaKit

@Suite("TranscriptMerger")
struct TranscriptMergerTests {

  @Test("scala i sortuje po czasie z etykietami Ja/Rozmówca")
  func mergesChronologically() {
    let mic = [
      WhisperSegment(fromMs: 0, toMs: 2000, text: "Cześć, dzięki że jesteś"),
      WhisperSegment(fromMs: 5000, toMs: 6000, text: "Ok, pokaż mi dashboard"),
    ]
    let system = [
      WhisperSegment(fromMs: 2500, toMs: 4000, text: "Hej, no to lecimy")
    ]

    let lines = TranscriptMerger.merge(mic: mic, system: system)

    #expect(lines.count == 3)
    #expect(lines[0].speaker == .me)
    #expect(lines[0].text == "Cześć, dzięki że jesteś")
    #expect(lines[1].speaker == .other)
    #expect(lines[1].text == "Hej, no to lecimy")
    #expect(lines[2].speaker == .me)
    #expect(lines[2].text == "Ok, pokaż mi dashboard")
  }

  @Test("offset startu przesuwa ścieżkę i zmienia kolejność")
  func startOffsetShiftsOrder() {
    let mic = [WhisperSegment(fromMs: 0, toMs: 1000, text: "mic pierwszy w pliku")]
    let system = [WhisperSegment(fromMs: 0, toMs: 1000, text: "system pierwszy w pliku")]

    // System ruszył 500 ms PRZED mikrofonem → system ma być pierwszy.
    let lines = TranscriptMerger.merge(
      mic: mic, system: system, micStartOffsetMs: 500, systemStartOffsetMs: 0)

    #expect(lines.first?.speaker == .other)
    #expect(lines.first?.text == "system pierwszy w pliku")
  }

  @Test("remis czasu: Ja przed Rozmówcą, deterministycznie")
  func tieBreakMeFirst() {
    let mic = [WhisperSegment(fromMs: 1000, toMs: 2000, text: "ja")]
    let system = [WhisperSegment(fromMs: 1000, toMs: 2000, text: "on")]
    let lines = TranscriptMerger.merge(mic: mic, system: system)
    #expect(lines[0].speaker == .me)
    #expect(lines[1].speaker == .other)
  }

  @Test("timestamp formatuje mm:ss oraz h:mm:ss")
  func timestampFormat() {
    #expect(TranscriptMerger.timestamp(65_000) == "01:05")
    #expect(TranscriptMerger.timestamp(3_725_000) == "1:02:05")
    #expect(TranscriptMerger.timestamp(0) == "00:00")
  }

  @Test("markdown zawiera etykiety i nagłówek")
  func markdownRender() {
    let lines = TranscriptMerger.merge(
      mic: [WhisperSegment(fromMs: 0, toMs: 1000, text: "test")], system: [])
    let md = TranscriptMerger.markdown(lines, title: "Rozmowa X")
    #expect(md.contains("# Rozmowa X"))
    #expect(md.contains("Ja:"))
    #expect(md.contains("test"))
  }
}

@Suite("WhisperJSON")
struct WhisperJSONTests {

  @Test("parsuje offsety i tekst, pomija puste")
  func parsesSegments() throws {
    let json = """
      {
        "transcription": [
          { "offsets": { "from": 0, "to": 4700 }, "text": " Cześć, to jest test." },
          { "offsets": { "from": 4700, "to": 5000 }, "text": "   " },
          { "offsets": { "from": 5000, "to": 8000 }, "text": "Drugi segment" }
        ]
      }
      """.data(using: .utf8)!

    let segs = try WhisperJSON.parse(json)
    #expect(segs.count == 2)
    #expect(segs[0].fromMs == 0)
    #expect(segs[0].toMs == 4700)
    #expect(segs[0].text == "Cześć, to jest test.")
    #expect(segs[1].text == "Drugi segment")
  }

  @Test("brak transcription = pusto, nie błąd")
  func emptyTranscription() throws {
    let json = "{ \"result\": { \"language\": \"pl\" } }".data(using: .utf8)!
    let segs = try WhisperJSON.parse(json)
    #expect(segs.isEmpty)
  }
}
