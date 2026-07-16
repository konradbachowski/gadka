// swift-tools-version: 6.0
//
//  Package.swift
//  gadka — menu bar recorder + transkrypcja z podziałem Ja/Rozmówca
//

import PackageDescription

let package = Package(
  name: "Gadka",
  platforms: [.macOS(.v15)],
  products: [
    // Tylko biblioteka. Aplikacja (Sources/Gadka) budowana jest wyłącznie przez
    // XcodeGen/xcodebuild do gadka.app — SPM executable o tej samej nazwie
    // kolidował z targetem app (link szedł do gołej binarki zamiast do bundla).
    .library(name: "GadkaKit", targets: ["GadkaKit"]),
  ],
  targets: [
    .target(
      name: "GadkaKit",
      path: "Sources/GadkaKit",
      swiftSettings: [
        // v5 language mode: CoreAudio / AVAudioEngine callbacks are not
        // Sendable-friendly; strict concurrency would drown the audio layer
        // in false positives. Logic here is guarded by explicit queues.
        .swiftLanguageMode(.v5)
      ]
    ),
    .testTarget(
      name: "GadkaKitTests",
      dependencies: ["GadkaKit"],
      path: "Tests/GadkaKitTests",
      swiftSettings: [
        .swiftLanguageMode(.v5)
      ]
    ),
  ]
)
