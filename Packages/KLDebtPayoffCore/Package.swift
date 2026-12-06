// swift-tools-version:5.9
import PackageDescription

// KL Debt Payoff core logic: the Android app's pure Kotlin logic (Calc.kt, Store.kt JSON, formatting) ported line for line.
// No UIKit/SwiftUI here, so it builds and tests on Linux too.
let package = Package(
    name: "KLDebtPayoffCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "KLDebtPayoffCore", targets: ["KLDebtPayoffCore"])],
    targets: [
        .target(name: "KLDebtPayoffCore"),
        .testTarget(name: "KLDebtPayoffCoreTests", dependencies: ["KLDebtPayoffCore"]),
    ]
)
