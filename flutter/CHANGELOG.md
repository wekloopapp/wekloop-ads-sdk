# Changelog

## 0.3.3
- `WekLoopAdSlot` now automatically waits and loads as soon as `WekLoopAdsSdk.initialize(...)` completes when initialized asynchronously (for example, after AdMob or consent flows), with a graceful 5-second fallback if never initialized.
- Added `WekLoopAdsSdk.isInitialized` getter, empty `apiKey` validation in `initialize()`, and a debug-mode warning when `requestAd()` is called before initialization.

## 0.3.2
- Disabled automatic HTTP 30x redirects in `WekLoopAdsSdk` to protect `x-wekloop-sdk-key`.
- Added ≥50% viewport visibility verification before firing `WekLoopAdSlot` impressions.
- Added optional `userId` and `customData` SSV parameters to `recordRewardComplete`.
- Added `errorBuilder` fallback on `Image.network` in `_AdMediaFrame`.

## 0.3.1
- Aligned Full Screen, Rewarded, Banner, and In-Feed ad styling with WekLoop's native feed ads (removed advertiser initial symbol box, crisp `Sponsored` badge, clean white / WhatsApp CTA buttons with chevron).
- Added automatic iOS (`App Store`) and Android (`Google Play`) store URL resolution, `x-wekloop-platform` client header, and `Install Now` CTA normalization.
- Upgraded Rewarded ads to support server-driven watch duration (10s–30s for live video ads, 10s live images, 5s Test Mode), smooth dimmed-white top progress bar, and clean floating `Reward unlocked` indicator.
- Refined adaptive static image framing so `4:5` flyers, `1:1` squares, and `16:9` landscape images render uncropped over a blurred ambient backdrop above the footer while `9:16` stays edge-to-edge.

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
