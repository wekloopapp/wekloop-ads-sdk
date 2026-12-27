# Changelog

## 0.3.0
- Upgraded **Full Screen** (`WekLoopInterstitialAd`) and **Rewarded** (`WekLoopRewardedAd`) to true edge-to-edge full-bleed layouts with top countdown ring / progress bar, mute toggle, advertiser footer, and inline early-exit prompt on Rewarded ads.
- Added 0ms preload caches (`WekLoopInterstitialAd.preload`, `WekLoopRewardedAd.preload`, and `isPreloaded`) with 8-minute TTL and optional `precacheImage`.
- Added lifecycle-aware **banner auto-refresh** (`enableAutoRefresh`, `refreshInterval`, default 60s, min 30s).
- Added dismissible **`×` Close** button on **Banner** and **In-Feed** `WekLoopAdSlot` placements (`dismissible`, `onDismiss`) plus broken-image `errorBuilder` fallbacks.
- Aligned SDK colors with WekLoop's `#10B970` brand green and neutral obsidian `#09090B` / `#111114` surfaces.

## 0.2.0
- Added pluggable `WekLoopVideoBuilder` hook across `WekLoopAdsSdk.initialize`, `WekLoopAdSlot` (In-Feed), `WekLoopInterstitialAd.show` (Full Screen), and `WekLoopRewardedAd.show` (Rewarded).
- Added built-in Mute/Unmute overlay pill and automatic poster image fallback via `_AdMediaFrame`.
- Split companion `video_player`-based implementation into the `wekloop_ads_video` package so core `wekloop_ads_sdk` stays lightweight.
- Published official package metadata for `pub.dev` (verified publisher `wekloop.com`).

## 0.1.0
- Initial release with `WekLoopAdsSdk`, `WekLoopAdSlot` (Banner & In-Feed), `WekLoopInterstitialAd` (Full Screen), and `WekLoopRewardedAd` (Rewarded).
- Automatic viewability tracking, deduplicated clicks, Test Mode support, and optional `fallbackBuilder`.
