# @wekloop/ads-sdk

Official Web, TypeScript, and React SDK for the **WekLoop Ads Audience Network** — monetize websites and web apps across Zambia and Africa with Zambian Kwacha (ZMW) Mobile Money payouts.

- **Publisher Console:** [https://business.wekloop.com/publisher-sdk](https://business.wekloop.com/publisher-sdk)
- **Developer Docs:** [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk)

## Installation
```bash
npm install @wekloop/ads-sdk
```

Or drop in the versioned hosted script tag with Subresource Integrity (SRI):
```html
<script
  src="https://api.wekloop.com/v1/ads-sdk/v/0.2.1/wekloop-ads.js"
  integrity="sha384-REPLACE_WITH_X_CONTENT_SRI_HEADER"
  crossorigin="anonymous"
></script>
```
You can fetch the current `X-Content-SRI` header directly from `GET https://api.wekloop.com/v1/ads-sdk/v/0.2.1/wekloop-ads.js`.

For **Rewarded** placements, the SDK automatically calls `POST /v1/ads-sdk/reward-complete` before invoking `onReward`, returning a server-signed `rewardReceipt` that you can verify on your backend (or receive via your configured HTTPS SSV callback URL).

## Vanilla JS / TypeScript
```ts
import WekLoopAds from '@wekloop/ads-sdk';

WekLoopAds.init({ apiKey: 'wk_pub_YOUR_KEY', country: 'ZM' });

WekLoopAds.mount('#wekloop-ad-slot', {
  adUnitId: 'wk_unit_YOUR_UNIT_ID',
  format: 'banner', // 'banner' | 'native_card' | 'interstitial' | 'rewarded'
  theme: 'dark',
  onNoFill: (reason, shouldFallback) => {
    if (shouldFallback) console.log('Render custom fallback:', reason);
  },
});

WekLoopAds.showRewarded({
  adUnitId: 'wk_unit_REWARDED_UNIT_ID',
  onReward: (reward) => console.log('Unlocked:', reward.amount),
});
```

## React / Next.js (`'use client'`)
```tsx
import { WekLoopAdSlot, useWekLoopRewardedAd } from '@wekloop/ads-sdk/react';

export function ArticleAd() {
  const rewarded = useWekLoopRewardedAd({
    apiKey: 'wk_pub_YOUR_KEY',
    adUnitId: 'wk_unit_REWARDED_UNIT_ID',
  });

  return (
    <>
      <WekLoopAdSlot
        apiKey="wk_pub_YOUR_KEY"
        adUnitId="wk_unit_BANNER_UNIT_ID"
        format="banner"
        theme="dark"
      />
      <button onClick={() => void rewarded.show({ onReward: (r) => console.log(r) })}>
        Watch Ad for Reward
      </button>
    </>
  );
}
```
