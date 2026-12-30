# WekLoopAds (iOS Swift SDK)

Official iOS Swift Package Manager (SPM) & CocoaPods SDK for the **WekLoop Ads Audience Network**.

## Installation

### Swift Package Manager (Xcode)
1. Open **File → Add Package Dependencies…**
2. Enter: `https://github.com/wekloopapp/wekloop-ads-sdk`
3. Select **Up to Next Minor** from `0.3.2` and add **WekLoopAds**.

### CocoaPods
```ruby
pod 'WekLoopAds', '~> 0.3.2'
```

## Quickstart
```swift
import SwiftUI
import WekLoopAds

@main
struct MyApp: App {
    init() {
        WekLoopAdsSdk.initialize(apiKey: "wk_pub_YOUR_KEY", country: "ZM")
    }

    var body: some Scene {
        WindowGroup {
            WekLoopAdSlotView(
                adUnitId: "wk_unit_YOUR_UNIT_ID",
                darkMode: true,
                onNoFill: { reason, shouldFallback in
                    // Optional custom fallback
                }
            )
            .padding()
        }
    }
}
```

For full REST API details, ownership verification, and ZMW payouts, visit [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk).
