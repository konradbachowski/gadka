import SwiftUI

struct RecorderMenu: View {
  @ObservedObject var store: RecorderStore

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      header
      Divider()
      recordButton
      if let warning = store.warning {
        Label(warning, systemImage: "exclamationmark.triangle")
          .font(.caption)
          .foregroundStyle(.orange)
          .fixedSize(horizontal: false, vertical: true)
      }
      preview
      Divider()
      footer
    }
    .padding(16)
  }

  private var header: some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 3) {
        Text("gadka")
          .font(.system(.title2, design: .rounded, weight: .semibold))
        Text(store.statusLine)
          .font(.callout)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      if store.isRecording {
        Circle().fill(.red).frame(width: 10, height: 10)
          .opacity(0.9)
      }
    }
  }

  @ViewBuilder
  private var recordButton: some View {
    let transcribing = store.phase == .transcribing
    Button {
      store.toggleRecording()
    } label: {
      HStack {
        Image(systemName: store.isRecording ? "stop.fill" : "record.circle")
        Text(store.isRecording ? "Zatrzymaj i transkrybuj" : "Nagrywaj")
          .fontWeight(.medium)
        Spacer()
        if store.isRecording {
          Text(RecorderStore.clock(store.elapsed))
            .font(.system(.body, design: .monospaced))
        }
      }
      .padding(10)
      .frame(maxWidth: .infinity)
      .background(
        store.isRecording ? Color.red.opacity(0.18) : Color.accentColor.opacity(0.18),
        in: RoundedRectangle(cornerRadius: 8))
    }
    .buttonStyle(.plain)
    .disabled(transcribing)

    if transcribing {
      HStack(spacing: 8) {
        ProgressView().controlSize(.small)
        Text("Transkrybuję nagranie…").font(.caption).foregroundStyle(.secondary)
      }
    }
  }

  @ViewBuilder
  private var preview: some View {
    if !store.lastPreview.isEmpty {
      ScrollView {
        Text(store.lastPreview)
          .font(.system(.caption, design: .monospaced))
          .frame(maxWidth: .infinity, alignment: .leading)
          .textSelection(.enabled)
      }
      .frame(maxHeight: 160)
      .padding(8)
      .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
  }

  private var footer: some View {
    HStack {
      Button {
        store.openLastFolder()
      } label: {
        Label("Otwórz folder", systemImage: "folder")
      }
      .disabled(store.lastResultFolder == nil)

      Button {
        NSApplication.shared.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
      } label: {
        Label("Ustawienia", systemImage: "gearshape")
      }

      Spacer()

      Button {
        NSApp.terminate(nil)
      } label: {
        Label("Zamknij", systemImage: "power")
      }
    }
    .buttonStyle(.borderless)
    .labelStyle(.iconOnly)
  }
}
