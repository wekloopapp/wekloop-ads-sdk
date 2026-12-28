// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WekLoopAds",
    platforms: [
        .iOS(.v15)
    ],
    products: [
        .library(
            name: "WekLoopAds",
            targets: ["WekLoopAds"]
        )
    ],
    targets: [
        .target(
            name: "WekLoopAds",
            path: "ios/Sources/WekLoopAds",
            resources: [
                .copy("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
