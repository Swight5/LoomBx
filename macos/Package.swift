// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LoomBx",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "LoomBxCore", targets: ["LoomBxCore"]),
        .executable(name: "LoomBx", targets: ["LoomBx"])
    ],
    targets: [
        .target(
            name: "LoomBxCore",
            path: "Sources/LoomBxCore"
        ),
        .executableTarget(
            name: "LoomBx",
            dependencies: ["LoomBxCore"],
            path: "Sources/LoomBx",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreImage"),
                .linkedFramework("Vision"),
                .linkedFramework("PDFKit"),
                .linkedFramework("EventKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "LoomBxTests",
            dependencies: ["LoomBxCore"],
            path: "Tests/LoomBxTests"
        )
    ]
)
