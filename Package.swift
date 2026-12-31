// swift-tools-version: 6.2
// Builds the app's model code on its own so it can be tested with `swift test`.
import PackageDescription

let package = Package(
    name: "SMTPCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(
            name: "SMTPCore",
            path: "SMTP/SMTP/Model",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "SMTPCoreTests", dependencies: ["SMTPCore"]),
    ],
    swiftLanguageModes: [.v5]
)
