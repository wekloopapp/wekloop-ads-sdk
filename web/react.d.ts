import type { CSSProperties, JSX } from 'react';
import type {
  WekLoopAdFilledResponse,
  WekLoopAdFormat,
  WekLoopAdResponse,
  WekLoopAdReward,
  WekLoopAdTheme,
} from './index';

export interface WekLoopAdSlotProps {
  apiKey: string;
  adUnitId: string;
  format?: WekLoopAdFormat;
  theme?: WekLoopAdTheme;
  country?: string;
  apiBaseUrl?: string;
  className?: string;
  style?: CSSProperties;
  onFill?: (data: WekLoopAdFilledResponse) => void;
  onNoFill?: (reason: string, shouldFallback: boolean) => void;
  onClose?: () => void;
  onReward?: (reward: WekLoopAdReward) => void;
}

export declare function WekLoopAdSlot(props: WekLoopAdSlotProps): JSX.Element;

export interface UseWekLoopRewardedAdConfig {
  apiKey: string;
  adUnitId: string;
  country?: string;
  apiBaseUrl?: string;
}

export interface UseWekLoopRewardedAdShowOptions {
  onReward?: (reward: WekLoopAdReward) => void;
  onClose?: (rewardEarned: boolean) => void;
  onFill?: (data: WekLoopAdFilledResponse) => void;
  onNoFill?: (reason: string, shouldFallback: boolean) => void;
}

export declare function useWekLoopRewardedAd(config: UseWekLoopRewardedAdConfig): {
  show: (options?: UseWekLoopRewardedAdShowOptions) => Promise<WekLoopAdResponse>;
  loading: boolean;
};
