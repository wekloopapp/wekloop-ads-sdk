# Changelog

## 0.2.0
- Added pluggable `WekLoopVideoBuilder` hook across `WekLoopAdsSdk.initialize`, `WekLoopAdSlot` (In-Feed), `WekLoopInterstitialAd.show` (Full Screen), and `WekLoopRewardedAd.show` (Rewarded).
- Added built-in Mute/Unmute overlay pill and automatic poster image fallback via `_AdMediaFrame`.
- Split companion `video_player`-based implementation into the `wekloop_ads_video` package so core `wekloop_ads_sdk` stays lightweight.
- Published official package metadata for `pub.dev` (verified publisher `wekloop.com`).

## 0.1.0
- Initial release with `WekLoopAdsSdk`, `WekLoopAdSlot` (Banner & In-Feed), `WekLoopInterstitialAd` (Full Screen), and `WekLoopRewardedAd` (Rewarded).
- Automatic viewability tracking, deduplicated clicks, Test Mode support, and optional `fallbackBuilder`.
