# Changelog

## 0.3.2
- Added HLS playback support, server-driven `rewardDurationSeconds`, and React SSV `userId`/`customData` support.
- Aligned package version with the unified `v0.3.2` WekLoop Ads SDK release train.

## 0.2.1
- Fixed React 18/19 `StrictMode` double-mount cleanup and callback ref stability in `<WekLoopAdSlot />` (`@wekloop/ads-sdk/react`).
- Normalized `repository.url` in `package.json` to `git+https://...`.

## 0.2.0
- Published `@wekloop/ads-sdk` with CommonJS, ESM (`index.mjs`), TypeScript definitions (`index.d.ts`), and React/Next.js entrypoints (`@wekloop/ads-sdk/react`).
- Includes `WekLoopAdSlot` React component and `useWekLoopRewardedAd` hook with zero build step.
- Supports Banner, In-Feed, Full Screen, and Rewarded formats with HTML5 `<video>` playback, Mute/Unmute toggle, and automatic image fallback.
