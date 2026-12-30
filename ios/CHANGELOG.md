# Changelog

## 0.3.2
- Disabled automatic HTTP 30x redirects via custom `URLSessionTaskDelegate` to protect `x-wekloop-sdk-key`.
- Added ≥50% viewport visibility verification in `WekLoopAdSlotView` via `GeometryReader`.
- Added optional `userId` and `customData` SSV parameters to `recordRewardComplete`.
- Compacted spaces in `tel:` destination URLs so Zambian phone links open reliably.

## 0.2.0
- Initial iOS Swift Package Manager & CocoaPods release (`WekLoopAds`).
- Adds `WekLoopAdsSdk` (`async/await` `URLSession` client) and SwiftUI `WekLoopAdSlotView` supporting Banner & In-Feed placements with `AVKit` looping muted video playback, Mute/Unmute toggle, poster fallback, 1000ms viewability timer, and click reporting.
