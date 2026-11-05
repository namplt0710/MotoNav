// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MotoNavCore",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [.library(name: "MotoNavCore", targets: ["MotoNavCore"])],
    targets: [
        .target(name: "MotoNavCore"),
        .testTarget(name: "MotoNavCoreTests", dependencies: ["MotoNavCore"], resources: [.copy("Fixtures")]),
    ]
)
