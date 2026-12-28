// swift-tools-version:6.0
import PackageDescription
let brew = "/opt/homebrew/opt"
let include: [SwiftSetting] = [.unsafeFlags(["-Xcc", "-I\(brew)/whisper.cpp/include", "-Xcc", "-I\(brew)/ggml/include"])]
let link: [LinkerSetting] = [.unsafeFlags(["-L\(brew)/whisper.cpp/lib", "-L\(brew)/ggml/lib"])]
let package = Package(
    name: "LocalFlow", platforms: [.macOS("26.0")],
    targets: [
        .systemLibrary(name: "CWhisper"),
        .target(name: "LocalFlowCore", dependencies: ["CWhisper"], swiftSettings: include),
        .executableTarget(name: "LocalFlow", dependencies: ["LocalFlowCore"], swiftSettings: include, linkerSettings: link),
        .executableTarget(name: "SelfTest", dependencies: ["LocalFlowCore"], swiftSettings: include, linkerSettings: link),
    ],
    swiftLanguageModes: [.v5]
)
