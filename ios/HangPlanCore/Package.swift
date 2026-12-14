// swift-tools-version:6.2
// HangPlanCore: the app's pure logic (geometry, measuring, hanging, layout
// suggestions). Foundation only, so it builds and tests on Linux as well as
// on Apple platforms. Ported from the web app's src/geometry (the reference
// implementation), with its tests.
import PackageDescription

let package = Package(
    name: "HangPlanCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "HangPlanCore", targets: ["HangPlanCore"])],
    targets: [
        .target(name: "HangPlanCore"),
        .testTarget(name: "HangPlanCoreTests", dependencies: ["HangPlanCore"]),
    ]
)
