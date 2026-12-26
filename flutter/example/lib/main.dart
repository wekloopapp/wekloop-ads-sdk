import 'package:flutter/material.dart';
import 'package:wekloop_ads_sdk/wekloop_ads_sdk.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  WekLoopAdsSdk.initialize(
    apiKey: 'wk_pub_REPLACE_WITH_YOUR_KEY',
    country: 'ZM',
  );
  runApp(const WekLoopAdsExampleApp());
}

class WekLoopAdsExampleApp extends StatelessWidget {
  const WekLoopAdsExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WekLoop Ads SDK Example',
      theme: ThemeData.dark(useMaterial3: true),
      home: const DemoScreen(),
    );
  }
}

class DemoScreen extends StatelessWidget {
  const DemoScreen({super.key});

  static const String _bannerUnit = 'wk_unit_BANNER_ID';
  static const String _inFeedUnit = 'wk_unit_INFEED_ID';
  static const String _fullScreenUnit = 'wk_unit_FULLSCREEN_ID';
  static const String _rewardedUnit = 'wk_unit_REWARDED_ID';

  Future<void> _showFullScreen(BuildContext context) async {
    final ad = await WekLoopInterstitialAd.load(adUnitId: _fullScreenUnit);
    if (ad != null && context.mounted) {
      await ad.show(context);
    }
  }

  Future<void> _showRewarded(BuildContext context) async {
    final rewarded = await WekLoopRewardedAd.load(adUnitId: _rewardedUnit);
    if (rewarded != null && context.mounted) {
      await rewarded.show(
        context,
        onUserEarnedReward: (reward) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Reward unlocked: ${reward.amount}')),
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WekLoop Ads SDK Demo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const WekLoopAdSlot(
            adUnitId: _bannerUnit,
            darkMode: true,
          ),
          const SizedBox(height: 16),
          const WekLoopAdSlot(
            adUnitId: _inFeedUnit,
            darkMode: true,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => _showFullScreen(context),
            child: const Text('Show Full Screen Ad'),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => _showRewarded(context),
            child: const Text('Show Rewarded Ad'),
          ),
        ],
      ),
    );
  }
}
