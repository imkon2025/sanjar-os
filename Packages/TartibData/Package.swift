// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "TartibData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "TartibData", targets: ["TartibData"])],
    dependencies: [
        // Managed GRDB fork from the SQLCipher organisation: upstream sources, SQLCipher enabled.
        // Versions are exact on purpose. Update both by hand and run the tests.
        .package(url: "https://github.com/sqlcipher/GRDB.swift.git", exact: "7.12.1"),
        .package(url: "https://github.com/sqlcipher/SQLCipher.swift.git", exact: "4.22.0"),
    ],
    targets: [
        .target(name: "TartibData", dependencies: [
            .product(name: "GRDB", package: "GRDB.swift"),
            .product(name: "SQLCipher", package: "SQLCipher.swift"),
        ]),
        .testTarget(name: "TartibDataTests", dependencies: [
            "TartibData",
            .product(name: "GRDB", package: "GRDB.swift"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
