// swift-tools-version:6.2
import PackageDescription

/// Every target uses the Swift 6 language mode, the default for this tools version, so
/// the compiler checks that state shared between threads is accessed safely.
let package = Package(
    name: "XM6Control",
    // Text is written in English; Resources/Localizable.xcstrings in each target holds
    // the translations.
    defaultLocalization: "en",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "SonyHeadphonesKit", targets: ["SonyHeadphonesKit"]),
        .library(name: "XM6Shared", targets: ["XM6Shared"]),
    ],
    targets: [
        .target(
            name: "SonyHeadphonesKit",
            resources: [.process("Resources")],
            linkerSettings: [
                .linkedFramework("IOBluetooth"),
            ]
        ),
        // Snapshot and command mailbox shared by the app and its WidgetKit extension.
        .target(
            name: "XM6Shared",
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "XM6Control",
            dependencies: ["SonyHeadphonesKit", "XM6Shared"],
            exclude: ["Resources"]
        ),
        // Developer tool: connects to the headphones and sends raw hex payloads,
        // printing every reply. Used to verify command layouts on real hardware.
        .executableTarget(
            name: "XM6Probe",
            dependencies: ["SonyHeadphonesKit"],
            exclude: ["Info.plist"],
            linkerSettings: [
                // Embed Info.plist into the binary so the Bluetooth privacy check
                // (NSBluetoothAlwaysUsageDescription) passes for a bare CLI tool.
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/XM6Probe/Info.plist",
                ]),
            ]
        ),
        // Protocol tests (Swift Testing), no Bluetooth needed: `swift test`.
        .testTarget(
            name: "SonyHeadphonesKitTests",
            dependencies: ["SonyHeadphonesKit"]
        ),
        // Tests of app logic that needs neither a window nor the headphones.
        .testTarget(
            name: "XM6ControlTests",
            dependencies: ["XM6Control", "SonyHeadphonesKit", "XM6Shared"]
        ),
    ]
)
