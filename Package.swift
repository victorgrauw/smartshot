// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SmartShot",
    platforms: [.macOS(.v14)],
    targets: [
        // Logique sans interface : listing, géométrie de l'éventail, document. Testable seule.
        .target(name: "SmartShotCore"),
        // L'app (agent piloté par un document posé dans le Dock).
        .executableTarget(name: "SmartShot", dependencies: ["SmartShotCore"]),
        .testTarget(name: "SmartShotCoreTests", dependencies: ["SmartShotCore"]),
    ],
    swiftLanguageModes: [.v5]
)
