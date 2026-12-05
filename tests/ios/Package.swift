// swift-tools-version: 5.7
import PackageDescription

let package = Package(
  name: "PcmPlayerNativeTests",
  targets: [
    .target(name: "PcmPlaybackCore"),
    .testTarget(name: "PcmPlaybackTests", dependencies: ["PcmPlaybackCore"])
  ]
)
