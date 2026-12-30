'use client';

import * as React from 'react';
import WekLoopAds from './index.mjs';

/**
 * Drop-in React component for Banner, In-Feed, Full Screen, or Rewarded placements.
 * Safe under React 18/19 StrictMode double-mounts.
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
  const callbacksRef = React.useRef({ onFill, onNoFill, onClose, onReward });

  React.useEffect(() => {
    callbacksRef.current = { onFill, onNoFill, onClose, onReward };
  });

  React.useEffect(() => {
    const el = containerRef.current;
    if (!el || !apiKey || !adUnitId) return;

    let cancelled = false;
    const controller = typeof AbortController === 'function' ? new AbortController() : null;
    let cleanupFn = null;

    WekLoopAds.init({ apiKey, apiBaseUrl, country });
    void WekLoopAds.mount(el, {
      adUnitId,
      format,
      theme,
      country,
      signal: controller ? controller.signal : undefined,
      onCleanup: (fn) => {
        if (cancelled) {
          fn?.();
        } else {
          cleanupFn = fn;
        }
      },
      onFill: (data) => {
        if (!cancelled) callbacksRef.current.onFill?.(data);
      },
      onNoFill: (reason, shouldFallback) => {
        if (!cancelled) callbacksRef.current.onNoFill?.(reason, shouldFallback);
      },
      onClose: (rewardEarned) => {
        if (!cancelled) callbacksRef.current.onClose?.(rewardEarned);
      },
      onReward: (reward) => {
        if (!cancelled) callbacksRef.current.onReward?.(reward);
      },
    });

    return () => {
      cancelled = true;
      controller?.abort();
      cleanupFn?.();
      cleanupFn = null;
      if (el) {
        if (typeof el.replaceChildren === 'function') {
          el.replaceChildren();
        } else {
          el.textContent = '';
        }
      }
    };
  }, [apiKey, adUnitId, format, theme, country, apiBaseUrl]);

  return React.createElement('div', { ref: containerRef, className, style });
}

/**
 * React hook for triggering Rewarded ads on demand.
 */
export function useWekLoopRewardedAd({ apiKey, adUnitId, country, apiBaseUrl }) {
  const [loading, setLoading] = React.useState(false);

  const show = React.useCallback(
    async ({ onReward, onClose, onFill, onNoFill, userId, customData } = {}) => {
      if (!apiKey || !adUnitId) {
        throw new Error('useWekLoopRewardedAd requires apiKey and adUnitId');
      }
      setLoading(true);
      try {
        WekLoopAds.init({ apiKey, apiBaseUrl, country });
        return await WekLoopAds.showRewarded({
          adUnitId,
          country,
          userId,
          customData,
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
