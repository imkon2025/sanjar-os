// swift-tools-version: 6.1
import PackageDescription

// The rules of TARTIB: BUSINESS LIFE. Foundation only, and deliberately no dependency on TartibData:
// the game cannot reach the user's real tasks or money.
let package = Package(
    name: "GameCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "GameCore", targets: ["GameCore"])],
    targets: [
        .target(name: "GameCore"),
        .testTarget(name: "GameCoreTests", dependencies: ["GameCore"]),
    ],
    swiftLanguageModes: [.v5]
)
