# wekloop_ads_sdk

Official Flutter SDK for the **WekLoop Ads Audience Network** — monetize Android, iOS, and cross-platform Flutter apps across Zambia and Africa with Zambian Kwacha (ZMW) Mobile Money payouts.

- **Publisher Console:** [https://business.wekloop.com/publisher-sdk](https://business.wekloop.com/publisher-sdk)
- **Developer Docs:** [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk)
- **Optional Native Video Add-On:** [`wekloop_ads_video`](https://pub.dev/packages/wekloop_ads_video)

## Supported Formats
- **Banner** (`banner`) — compact horizontal slot
- **In-Feed** (`native_card`) — native card inside feeds and lists
- **Full Screen** (`interstitial`) — modal ad with 3-second close countdown
- **Rewarded** (`rewarded`) — opt-in 5-second countdown with single reward callback

## Installation
```bash
flutter pub add wekloop_ads_sdk
```

For optional native video playback powered by `video_player`, also install:
```bash
flutter pub add wekloop_ads_video
```

## Quickstart

> **`wk_pub_...` is a publishable client key** (just like an AdMob App ID) — pass it directly in `WekLoopAdsSdk.initialize(apiKey: 'wk_pub_YOUR_KEY')`. No `.env` files or `--dart-define` build flags are required. If you initialize asynchronously (for example, after `MobileAds.instance.initialize()`), any `WekLoopAdSlot` already on screen automatically waits and loads as soon as `initialize()` completes.

```dart
import 'package:flutter/material.dart';
import 'package:wekloop_ads_sdk/wekloop_ads_sdk.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  WekLoopAdsSdk.initialize(
    apiKey: 'wk_pub_YOUR_KEY',
    country: 'ZM',
  );
  runApp(const MyApp());
}
```

### Banner or In-Feed Slot (with `×` close & auto-refresh)
```dart
WekLoopAdSlot(
  adUnitId: 'wk_unit_YOUR_UNIT_ID',
  darkMode: true,
  dismissible: true,
  enableAutoRefresh: true,
  refreshInterval: const Duration(seconds: 60),
  fallbackBuilder: (_) => const SizedBox.shrink(),
);
```

### Full Screen Ad (preload for 0ms open)
```dart
await WekLoopInterstitialAd.preload(
  adUnitId: 'wk_unit_YOUR_INTERSTITIAL_UNIT',
  context: context,
);

final ad = await WekLoopInterstitialAd.load(
  adUnitId: 'wk_unit_YOUR_INTERSTITIAL_UNIT',
);
if (ad != null && context.mounted) {
  await ad.show(context);
}
```

### Rewarded Ad (preload for 0ms open)
```dart
await WekLoopRewardedAd.preload(
  adUnitId: 'wk_unit_YOUR_REWARDED_UNIT',
  context: context,
);

final rewarded = await WekLoopRewardedAd.load(
  adUnitId: 'wk_unit_YOUR_REWARDED_UNIT',
);
if (rewarded != null && context.mounted) {
  await rewarded.show(
    context,
    onUserEarnedReward: (reward) {
      debugPrint('Reward earned: ${reward.type} x${reward.amount}');
    },
  );
}
```

## Support
Questions or review help? Email [ads@wekloop.com](mailto:ads@wekloop.com) or visit [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk).
