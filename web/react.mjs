'use client';

import * as React from 'react';
import WekLoopAds from './index.mjs';

/**
 * Drop-in React component for Banner, In-Feed, Full Screen, or Rewarded placements.
 */
export function WekLoopAdSlot({
  apiKey,
  adUnitId,
  format = 'banner',
  theme = 'dark',
  country,
  apiBaseUrl,
  className,
  style,
  onFill,
  onNoFill,
  onClose,
  onReward,
}) {
  const containerRef = React.useRef(null);

  React.useEffect(() => {
    const el = containerRef.current;
    if (!el || !apiKey || !adUnitId) return;

    WekLoopAds.init({ apiKey, apiBaseUrl, country });
    void WekLoopAds.mount(el, {
      adUnitId,
      format,
      theme,
      country,
      onFill,
      onNoFill,
      onClose,
      onReward,
    });
  }, [apiKey, adUnitId, format, theme, country, apiBaseUrl]);

  return React.createElement('div', { ref: containerRef, className, style });
}

/**
 * React hook for triggering Rewarded ads on demand.
 */
export function useWekLoopRewardedAd({ apiKey, adUnitId, country, apiBaseUrl }) {
  const [loading, setLoading] = React.useState(false);

  const show = React.useCallback(
    async ({ onReward, onClose, onFill, onNoFill } = {}) => {
      if (!apiKey || !adUnitId) {
        throw new Error('useWekLoopRewardedAd requires apiKey and adUnitId');
      }
      setLoading(true);
      try {
        WekLoopAds.init({ apiKey, apiBaseUrl, country });
        return await WekLoopAds.showRewarded({
          adUnitId,
          country,
          onReward,
          onClose,
          onFill,
          onNoFill,
        });
      } finally {
        setLoading(false);
      }
    },
    [apiKey, adUnitId, country, apiBaseUrl],
  );

  return { show, loading };
}
