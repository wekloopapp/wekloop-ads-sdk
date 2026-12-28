# wekloop_ads_video

Optional native video playback companion package for [`wekloop_ads_sdk`](https://pub.dev/packages/wekloop_ads_sdk), powered by `package:video_player`.

Keeping video playback in this companion package ensures `wekloop_ads_sdk` stays lightweight for apps that only render image creatives or supply their own custom video player.

## Installation
```bash
flutter pub add wekloop_ads_sdk wekloop_ads_video
```

## Usage
```dart
import 'package:flutter/material.dart';
import 'package:wekloop_ads_sdk/wekloop_ads_sdk.dart';
import 'package:wekloop_ads_video/wekloop_ads_video.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  WekLoopAdsSdk.initialize(
    apiKey: 'wk_pub_YOUR_KEY',
    videoBuilder: WekLoopNativeVideoPlayer.builder,
  );
  runApp(const MyApp());
}
```

You can also pass `WekLoopNativeVideoPlayer.builder` per placement (`WekLoopAdSlot`, `WekLoopInterstitialAd.show`, or `WekLoopRewardedAd.show`).

## Documentation
- Developer Docs: [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk)
- Publisher Console: [https://business.wekloop.com/publisher-sdk](https://business.wekloop.com/publisher-sdk)
