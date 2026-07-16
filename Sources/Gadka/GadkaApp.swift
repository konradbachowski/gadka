import AppKit
import SwiftUI

@main
struct GadkaApp: App {
  @StateObject private var store = RecorderStore()

  init() {
    NSApplication.shared.setActivationPolicy(.accessory)  // tylko menu bar, bez ikony w docku
  }

  var body: some Scene {
    MenuBarExtra {
      RecorderMenu(store: store)
        .frame(width: 340)
    } label: {
      Image(systemName: store.menuSymbol)
    }
    .menuBarExtraStyle(.window)

    Settings {
      GadkaSettings(store: store)
        .frame(width: 420)
    }
  }
}
