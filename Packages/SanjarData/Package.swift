// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "SanjarData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SanjarData", targets: ["SanjarData"])],
    dependencies: [
        // Managed GRDB fork from the SQLCipher organisation: upstream sources, SQLCipher enabled.
        // Versions are exact on purpose. Update both by hand and run the tests.
        .package(url: "https://github.com/sqlcipher/GRDB.swift.git", exact: "7.12.1"),
        .package(url: "https://github.com/sqlcipher/SQLCipher.swift.git", exact: "4.22.0"),
    ],
    targets: [
        .target(name: "SanjarData", dependencies: [
            .product(name: "GRDB", package: "GRDB.swift"),
            .product(name: "SQLCipher", package: "SQLCipher.swift"),
        ]),
        .testTarget(name: "SanjarDataTests", dependencies: [
            "SanjarData",
            .product(name: "GRDB", package: "GRDB.swift"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
