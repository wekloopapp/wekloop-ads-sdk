# @wekloop/ads-sdk

Official Web, TypeScript, and React SDK for the **WekLoop Ads Audience Network** — monetize websites and web apps across Zambia and Africa with Zambian Kwacha (ZMW) Mobile Money payouts.

- **Publisher Console:** [https://ads.wekloop.com/publisher-sdk](https://ads.wekloop.com/publisher-sdk)
- **Developer Docs:** [https://wekloop.com/developers/ads-sdk](https://wekloop.com/developers/ads-sdk)

## Installation
```bash
npm install @wekloop/ads-sdk
```

Or drop in the hosted script tag directly without a bundler:
```html
<script src="https://api.wekloop.com/v1/ads-sdk/wekloop-ads.js"></script>
```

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
