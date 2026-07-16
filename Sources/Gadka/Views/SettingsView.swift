import GadkaKit
import SwiftUI

struct GadkaSettings: View {
  @ObservedObject var store: RecorderStore

  private var resolvedWhisper: String { GadkaConfig.discoverWhisper().path }
  private var resolvedFFmpeg: String { GadkaConfig.discoverFFmpeg().path }
  private var resolvedModel: String { GadkaConfig.discoverModel().lastPathComponent }
  private var outputRoot: String { GadkaConfig.defaultOutputRoot().path }

  var body: some View {
    Form {
      Section("Transkrypcja") {
        Picker("Język", selection: $store.language) {
          Text("Polski").tag("pl")
          Text("Angielski").tag("en")
          Text("Auto").tag("auto")
        }
        Toggle("Czyść głos przed transkrypcją (wolniej)", isOn: $store.cleanAudio)
      }

      Section("Wykryte narzędzia") {
        LabeledContent("whisper-cli", value: resolvedWhisper)
        LabeledContent("ffmpeg", value: resolvedFFmpeg)
        LabeledContent("model", value: resolvedModel)
        LabeledContent("nagrania", value: outputRoot)
      }
      .font(.caption)

      Section {
        Text(
          "Ścieżki nadpiszesz zmiennymi: GADKA_WHISPER, GADKA_FFMPEG, GADKA_MODEL, GADKA_OUTPUT."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }
    }
    .formStyle(.grouped)
    .padding(20)
  }
}
