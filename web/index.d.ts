export type WekLoopAdFormat = 'banner' | 'native_card' | 'interstitial' | 'rewarded';

export type WekLoopAdTheme = 'dark' | 'light';

export interface WekLoopAdsConfig {
  apiKey: string;
  apiBaseUrl?: string;
  country?: string;
}

export interface WekLoopAdCreative {
  campaignId?: string;
  creativeId?: string;
  advertiserName: string;
  headline?: string | null;
  caption?: string;
  format?: string;
  imageUrl?: string | null;
  playbackUrl?: string | null;
  aspectRatio?: string | null;
  callToAction?: string | null;
  ctaLabel?: string;
  destinationUrl: string;
}

export interface WekLoopAdReward {
  type: string;
  amount: number;
  adUnitId: string;
  eventToken: string;
}

export interface WekLoopAdFilledResponse {
  fill: true;
  isTestMode: boolean;
  adUnitId: string;
  format: WekLoopAdFormat;
  fallbackToAdMob?: boolean;
  eventToken: string;
  creative: WekLoopAdCreative;
  tracking?: {
    impressionPath: string;
    clickPath: string;
  };
}

export interface WekLoopAdNoFillResponse {
  fill: false;
  reason: string;
  fallbackToAdMob?: boolean;
}

export type WekLoopAdResponse = WekLoopAdFilledResponse | WekLoopAdNoFillResponse;

export interface WekLoopMountOptions {
  adUnitId: string;
  format?: WekLoopAdFormat;
  theme?: WekLoopAdTheme;
  country?: string;
  onFill?: (data: WekLoopAdFilledResponse) => void;
  onNoFill?: (reason: string, shouldFallback: boolean) => void;
  onClose?: () => void;
  onReward?: (reward: WekLoopAdReward) => void;
}

export interface WekLoopRewardedOptions {
  adUnitId: string;
  country?: string;
  onReward?: (reward: WekLoopAdReward) => void;
  onClose?: (rewardEarned: boolean) => void;
  onFill?: (data: WekLoopAdFilledResponse) => void;
  onNoFill?: (reason: string, shouldFallback: boolean) => void;
}

export interface WekLoopAdsApi {
  init: (config: WekLoopAdsConfig) => void;
  mount: (target: string | HTMLElement, options: WekLoopMountOptions) => Promise<WekLoopAdResponse>;
  showRewarded: (options: WekLoopRewardedOptions) => Promise<WekLoopAdResponse>;
}

export declare const init: WekLoopAdsApi['init'];
export declare const mount: WekLoopAdsApi['mount'];
export declare const showRewarded: WekLoopAdsApi['showRewarded'];
export declare const WekLoopAds: WekLoopAdsApi;
export default WekLoopAds;
