# WekLoop Ads SDK (Audience Network)

Official ad monetization SDK suite for Android, iOS, Cross-Platform (Flutter), Web, and React — connecting apps and websites across Zambia and Africa to WekLoop Ads demand paid in Zambian Kwacha (ZMW).

- **Self-serve console:** [https://business.wekloop.com/publisher-sdk](https://business.wekloop.com/publisher-sdk)
- **Public developer docs:** [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk)
- **AI-readable full spec (`llms-full.txt`):** [https://wekloop.com/llms-full.txt](https://wekloop.com/llms-full.txt)
- **Release & publishing guide:** [PUBLISHING.md](./PUBLISHING.md)
- **License:** MIT ([LICENSE](./LICENSE))

## Official Packages (`v0.3.2`)

| Platform | Package / Directory | One-Command Install |
| --- | --- | --- |
| **Flutter (Core)** | `wekloop_ads_sdk` ([`flutter/`](./flutter)) | `flutter pub add wekloop_ads_sdk` *(v0.3.3)* |
| **Flutter (Video add-on)** | `wekloop_ads_video` ([`flutter-video/`](./flutter-video)) | `flutter pub add wekloop_ads_video` |
| **Web / TypeScript / React** | `@wekloop/ads-sdk` ([`web/`](./web)) | `npm install @wekloop/ads-sdk` |
| **Android (Kotlin)** | `com.wekloop:ads-sdk` ([`android/`](./android)) | `implementation("com.wekloop:ads-sdk:0.3.2")` *(or JitPack)* |
| **iOS (Swift SPM / CocoaPods)** | `WekLoopAds` ([`ios/`](./ios)) | Swift Package URL or `pod 'WekLoopAds', '~> 0.3.2'` |

### Hosted Drop-In URLs (No Package Manager Required)
- Web JS Tag: `https://api.wekloop.com/v1/ads-sdk/wekloop-ads.js`
- Flutter Core: `https://api.wekloop.com/v1/ads-sdk/wekloop_ads_sdk.dart`
- Flutter Native Video Add-On: `https://api.wekloop.com/v1/ads-sdk/wekloop_ads_video.dart`

## Platform Highlights
- **4 clean ad formats:** **Banner** (`banner`), **In-Feed** (`native_card`), **Full Screen** (`interstitial`), and **Rewarded** (`rewarded`). Starter units auto-create for `Banner`, `In-Feed`, and `Full Screen`; `Rewarded` units can be added anytime.
- **Automated Ownership Verification:** Supports `app-ads.txt`, `wekloop-ads.txt`, and DNS `TXT` (`wekloop-site-verification=<token>`) with strict SSRF protection.
- **Default revenue share:** **65%** (`6500` bps, configurable per app up to 90%) in ZMW. Automated 14-day anti-fraud hold releases matured earnings for self-serve Zambian Mobile Money payouts (MTN MoMo, Airtel Money, Zamtel Kwacha, K50.00 minimum).
- **Safe Test Mode:** New self-serve apps start in `pending` review with `testMode: true`, serving a built-in WekLoop Test Ad (zero advertiser spend).
- **Built-in no-fill fallback:** When `fill: false`, SDKs notify `onNoFill` / render `fallbackBuilder` immediately so empty slots collapse or render your own promo cleanly.
- **Anti-fraud & analytics:** Built-in viewability checks, IP-binding validation, per-device/IP frequency capping (`30/hr`, `100/day`), and `7D / 14D / 30D` daily eCPM, CTR, per-unit, and per-country reports in the console.

## REST API Endpoints
Runtime endpoints (CORS-enabled for external websites, header `x-wekloop-sdk-key: wk_pub_...`):
- `POST https://api.wekloop.com/v1/ads-sdk/request`
- `POST https://api.wekloop.com/v1/ads-sdk/impression`
- `POST https://api.wekloop.com/v1/ads-sdk/click`

## Quickstarts

> **`wk_pub_...` is a publishable client key** (just like an AdMob App ID) — pass it directly into `initialize()` / `init()`. No `.env` files or build-flag setup is required.

### Flutter (`pub.dev`)
```dart
import 'package:wekloop_ads_sdk/wekloop_ads_sdk.dart';
import 'package:wekloop_ads_video/wekloop_ads_video.dart'; // optional

WekLoopAdsSdk.initialize(
  apiKey: 'wk_pub_YOUR_KEY',
  videoBuilder: WekLoopNativeVideoPlayer.builder, // optional
);

WekLoopAdSlot(adUnitId: 'wk_unit_YOUR_UNIT_ID');
```

### Web / React (`npm`)
```tsx
import { WekLoopAdSlot } from '@wekloop/ads-sdk/react';

<WekLoopAdSlot apiKey="wk_pub_YOUR_KEY" adUnitId="wk_unit_YOUR_UNIT_ID" format="banner" />
```

### Android (Kotlin)
```kotlin
WekLoopAdsSdk.initialize(apiKey = "wk_pub_YOUR_KEY", country = "ZM")
adView.loadAd(adUnitId = "wk_unit_YOUR_UNIT_ID")
```

### iOS (SwiftUI)
```swift
WekLoopAdsSdk.initialize(apiKey: "wk_pub_YOUR_KEY", country: "ZM")
WekLoopAdSlotView(adUnitId: "wk_unit_YOUR_UNIT_ID")
```

## Support
Questions, integration help, or app reviews: [ads@wekloop.com](mailto:ads@wekloop.com).
