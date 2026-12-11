// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "CountedKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CountedCore", targets: ["CountedCore"]),
    ],
    targets: [
        // Pure logic: jobs, shifts, tip-out rules, totals, insights, CSV. No UI and no I/O,
        // so `swift test` runs it without a simulator.
        .target(name: "CountedCore"),
        .testTarget(name: "CountedCoreTests", dependencies: ["CountedCore"]),
    ]
)
