// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StackPaste",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "StackPaste", targets: ["StackPaste"])],
    targets: [.executableTarget(name: "StackPaste")]
)
