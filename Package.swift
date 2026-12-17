// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Termo",
  platforms: [.macOS(.v15)],
  products: [
    .executable(name: "Termo", targets: ["Termo"]),
    .executable(name: "termo-fan", targets: ["termo-fan"]),
    .library(name: "SMCKit", targets: ["SMCKit"]),
  ],
  targets: [
    .target(name: "SMCKit"),
    .executableTarget(name: "Termo", dependencies: ["SMCKit"]),
    .executableTarget(name: "termo-fan", dependencies: ["SMCKit"]),
    .testTarget(name: "SMCKitTests", dependencies: ["SMCKit"]),
  ]
)
