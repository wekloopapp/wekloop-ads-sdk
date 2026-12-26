library wekloop_ads_sdk;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Ad creative payload returned by the WekLoop Ads SDK when a placement fills.
class WekLoopAdCreative {
  const WekLoopAdCreative({
    required this.adUnitId,
    required this.format,
    required this.eventToken,
    required this.isTestMode,
    required this.fallbackToAdMob,
    required this.advertiserName,
    required this.caption,
    required this.ctaLabel,
    required this.destinationUrl,
    this.headline,
    this.imageUrl,
    this.playbackUrl,
  });

  final String adUnitId;
  final String format;
  final String eventToken;
  final bool isTestMode;
  final bool fallbackToAdMob;
  final String advertiserName;
  final String? headline;
  final String caption;
  final String? imageUrl;
  final String? playbackUrl;
  final String ctaLabel;
  final String destinationUrl;

  factory WekLoopAdCreative.fromResponse(Map<String, dynamic> json) {
    final c = Map<String, dynamic>.from(json['creative'] as Map? ?? const {});
    return WekLoopAdCreative(
      adUnitId: (json['adUnitId'] as String?) ?? '',
      format: (json['format'] as String?) ?? 'banner',
      eventToken: (json['eventToken'] as String?) ?? '',
      isTestMode: json['isTestMode'] == true,
      fallbackToAdMob: json['fallbackToAdMob'] != false,
      advertiserName: (c['advertiserName'] as String?) ?? 'WekLoop',
      headline: c['headline'] as String?,
      caption: (c['caption'] as String?) ?? '',
      imageUrl: c['imageUrl'] as String?,
      playbackUrl: c['playbackUrl'] as String?,
      ctaLabel: (c['ctaLabel'] as String?) ?? 'Learn More',
      destinationUrl: (c['destinationUrl'] as String?) ?? 'https://wekloop.com',
    );
  }
}

/// Builder callback used to render optional native video playback inside ad slots.
typedef WekLoopVideoBuilder = Widget Function(
  BuildContext context,
  String playbackUrl,
  String? posterUrl,
  bool muted,
);

/// Main client for initializing the WekLoop Ads SDK and tracking ad events.
class WekLoopAdsSdk {
  static String? _apiKey;
  static String _apiBaseUrl = 'https://api.wekloop.com/v1';
  static String? _country;
  static WekLoopVideoBuilder? _videoBuilder;

  static WekLoopVideoBuilder? get videoBuilder => _videoBuilder;

  static void initialize({
    required String apiKey,
    String apiBaseUrl = 'https://api.wekloop.com/v1',
    String? country,
    WekLoopVideoBuilder? videoBuilder,
  }) {
    _apiKey = apiKey.trim();
    _apiBaseUrl = apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    _country = country?.trim().toUpperCase();
    _videoBuilder = videoBuilder;
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final key = _apiKey;
    if (key == null || key.isEmpty) {
      throw StateError('Call WekLoopAdsSdk.initialize(apiKey: ...) first.');
    }
    final res = await http.post(
      Uri.parse('$_apiBaseUrl$path'),
      headers: {
        'Content-Type': 'application/json',
        'x-wekloop-sdk-key': key,
      },
      body: jsonEncode(body),
    );
    final decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const {'fill': false, 'reason': 'invalid_response', 'fallbackToAdMob': true};
  }

  static Future<WekLoopAdCreative?> requestAd({
    required String adUnitId,
    String? country,
    String? deviceId,
  }) async {
    try {
      final data = await _post('/ads-sdk/request', {
        'adUnitId': adUnitId,
        if ((country ?? _country) != null) 'country': country ?? _country,
        if (deviceId != null) 'deviceId': deviceId,
      });
      if (data['fill'] != true) return null;
      return WekLoopAdCreative.fromResponse(data);
    } catch (_) {
      return null;
    }
  }

  static Future<void> recordImpression({
    required String eventToken,
    required int viewDurationMs,
    String? deviceId,
  }) async {
    try {
      await _post('/ads-sdk/impression', {
        'eventToken': eventToken,
        'viewDurationMs': viewDurationMs,
        if (deviceId != null) 'deviceId': deviceId,
      });
    } catch (_) {}
  }

  static Future<void> recordClick({
    required String eventToken,
    String? deviceId,
  }) async {
    try {
      await _post('/ads-sdk/click', {
        'eventToken': eventToken,
        if (deviceId != null) 'deviceId': deviceId,
      });
    } catch (_) {}
  }
}

class _AdMediaFrame extends StatefulWidget {
  const _AdMediaFrame({
    required this.imageUrl,
    required this.playbackUrl,
    required this.height,
    this.videoBuilder,
    this.showVideoBadge = false,
  });

  final String? imageUrl;
  final String? playbackUrl;
  final double height;
  final WekLoopVideoBuilder? videoBuilder;
  final bool showVideoBadge;

  @override
  State<_AdMediaFrame> createState() => _AdMediaFrameState();
}

class _AdMediaFrameState extends State<_AdMediaFrame> {
  bool _muted = true;

  @override
  Widget build(BuildContext context) {
    final videoUrl = widget.playbackUrl?.trim() ?? '';
    final posterUrl = widget.imageUrl?.trim() ?? '';
    final builder = widget.videoBuilder ?? WekLoopAdsSdk.videoBuilder;
    final hasVideo = videoUrl.isNotEmpty;
    final hasPoster = posterUrl.isNotEmpty;

    if (hasVideo && builder != null) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            builder(context, videoUrl, hasPoster ? posterUrl : null, _muted),
            Positioned(
              bottom: 8,
              right: 8,
              child: Material(
                color: const Color(0xB8000000),
                borderRadius: BorderRadius.circular(99),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => setState(() => _muted = !_muted),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _muted ? 'Muted' : 'Sound',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!hasPoster) {
      return const SizedBox.shrink();
    }

    return Stack(
      children: [
        Image.network(
          posterUrl,
          height: widget.height,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
        if (widget.showVideoBadge && hasVideo)
          const Positioned(
            bottom: 8,
            left: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.all(Radius.circular(99)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'VIDEO AD',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Drop-in Banner or In-Feed slot with optional custom fallback builder and video hook.
class WekLoopAdSlot extends StatefulWidget {
  const WekLoopAdSlot({
    super.key,
    required this.adUnitId,
    this.fallbackBuilder,
    this.videoBuilder,
    this.darkMode = true,
    this.onFill,
    this.onNoFill,
  });

  final String adUnitId;
  final WidgetBuilder? fallbackBuilder;
  final WekLoopVideoBuilder? videoBuilder;
  final bool darkMode;
  final ValueChanged<WekLoopAdCreative>? onFill;
  final VoidCallback? onNoFill;

  @override
  State<WekLoopAdSlot> createState() => _WekLoopAdSlotState();
}

class _WekLoopAdSlotState extends State<WekLoopAdSlot> {
  WekLoopAdCreative? _creative;
  bool _loaded = false;
  Timer? _impTimer;
  bool _impSent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ad = await WekLoopAdsSdk.requestAd(adUnitId: widget.adUnitId);
    if (!mounted) return;
    setState(() {
      _creative = ad;
      _loaded = true;
    });
    if (ad == null) {
      widget.onNoFill?.call();
      return;
    }
    widget.onFill?.call(ad);
    final minMs =
        ad.format == 'interstitial' || ad.format == 'rewarded' ? 1500 : 1000;
    _impTimer = Timer(Duration(milliseconds: minMs), () {
      if (!mounted || _impSent) return;
      _impSent = true;
      WekLoopAdsSdk.recordImpression(
        eventToken: ad.eventToken,
        viewDurationMs: minMs,
      );
    });
  }

  @override
  void dispose() {
    _impTimer?.cancel();
    super.dispose();
  }

  Future<void> _openCta(WekLoopAdCreative ad) async {
    await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken);
    final uri = Uri.tryParse(ad.destinationUrl);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'tel')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final ad = _creative;
    if (ad == null) {
      return widget.fallbackBuilder?.call(context) ?? const SizedBox.shrink();
    }

    final bg = widget.darkMode ? const Color(0xFF0B0F14) : Colors.white;
    final fg = widget.darkMode ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final sub = widget.darkMode ? const Color(0xFF94A3B8) : const Color(0xFF475569);
    final border = widget.darkMode ? Colors.white12 : const Color(0xFFE2E8F0);
    const accent = Color(0xFF16C765);

    final badgeText = ad.isTestMode
        ? 'TEST AD · WekLoop Ads'
        : 'Sponsored · ${ad.advertiserName}';

    if (ad.format == 'native_card') {
      return Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _AdMediaFrame(
              imageUrl: ad.imageUrl,
              playbackUrl: ad.playbackUrl,
              height: 180,
              videoBuilder: widget.videoBuilder,
              showVideoBadge: true,
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    badgeText.toUpperCase(),
                    style: const TextStyle(
                      color: accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ad.headline ?? ad.advertiserName,
                    style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(ad.caption, style: TextStyle(color: sub, fontSize: 12.5)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _openCta(ad),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: const Color(0xFF06130B),
                      ),
                      child: Text(ad.ctaLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Compact Banner layout
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          if (ad.imageUrl != null && ad.imageUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(ad.imageUrl!, width: 46, height: 46, fit: BoxFit.cover),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  badgeText.toUpperCase(),
                  style: const TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  ad.headline ?? ad.advertiserName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                Text(
                  ad.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: sub, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () => _openCta(ad),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF06130B),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: Text(ad.ctaLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

/// Full-screen Interstitial Ad with 3-second close countdown.
class WekLoopInterstitialAd {
  WekLoopInterstitialAd._(this.creative);
  final WekLoopAdCreative creative;

  static Future<WekLoopInterstitialAd?> load({
    required String adUnitId,
    String? country,
  }) async {
    final ad = await WekLoopAdsSdk.requestAd(adUnitId: adUnitId, country: country);
    if (ad == null) return null;
    return WekLoopInterstitialAd._(ad);
  }

  Future<void> show(
    BuildContext context, {
    WekLoopVideoBuilder? videoBuilder,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _InterstitialDialog(
        creative: creative,
        videoBuilder: videoBuilder,
      ),
    );
  }
}

class _InterstitialDialog extends StatefulWidget {
  const _InterstitialDialog({
    required this.creative,
    this.videoBuilder,
  });
  final WekLoopAdCreative creative;
  final WekLoopVideoBuilder? videoBuilder;

  @override
  State<_InterstitialDialog> createState() => _InterstitialDialogState();
}

class _InterstitialDialogState extends State<_InterstitialDialog> {
  int _secondsLeft = 3;
  Timer? _timer;
  Timer? _impTimer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) t.cancel();
    });
    _impTimer = Timer(const Duration(milliseconds: 1500), () {
      WekLoopAdsSdk.recordImpression(
        eventToken: widget.creative.eventToken,
        viewDurationMs: 1600,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _impTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.creative;
    const accent = Color(0xFF16C765);
    return Dialog(
      backgroundColor: const Color(0xFF0B0F14),
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AdMediaFrame(
                imageUrl: ad.imageUrl,
                playbackUrl: ad.playbackUrl,
                height: 280,
                videoBuilder: widget.videoBuilder,
                showVideoBadge: true,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ad.isTestMode
                          ? 'TEST FULL SCREEN · WEKLOOP ADS'
                          : 'SPONSORED · ${ad.advertiserName.toUpperCase()}',
                      style: const TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ad.headline ?? ad.advertiserName,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(ad.caption, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken);
                          final uri = Uri.tryParse(ad.destinationUrl);
                          if (uri != null && (uri.scheme == 'https' || uri.scheme == 'tel')) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF06130B),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(ad.ctaLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: 10,
            right: 10,
            child: ElevatedButton(
              onPressed: _secondsLeft > 0 ? null : () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black87,
                disabledBackgroundColor: Colors.black54,
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white70,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              child: Text(
                _secondsLeft > 0 ? 'Close in ${_secondsLeft}s' : 'Close',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reward granted when a viewer completes a Rewarded ad countdown.
class WekLoopAdReward {
  const WekLoopAdReward({
    required this.type,
    required this.amount,
    required this.adUnitId,
  });

  final String type;
  final int amount;
  final String adUnitId;
}

/// Full-screen Rewarded Ad with 5-second progress bar and single reward callback.
class WekLoopRewardedAd {
  WekLoopRewardedAd._(this.creative);
  final WekLoopAdCreative creative;

  static Future<WekLoopRewardedAd?> load({
    required String adUnitId,
    String? country,
    String? deviceId,
  }) async {
    final ad = await WekLoopAdsSdk.requestAd(
      adUnitId: adUnitId,
      country: country,
      deviceId: deviceId,
    );
    if (ad == null) return null;
    return WekLoopRewardedAd._(ad);
  }

  Future<bool> show(
    BuildContext context, {
    required ValueChanged<WekLoopAdReward> onUserEarnedReward,
    WekLoopVideoBuilder? videoBuilder,
  }) async {
    final rewarded = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RewardedDialog(
        creative: creative,
        onUserEarnedReward: onUserEarnedReward,
        videoBuilder: videoBuilder,
      ),
    );
    return rewarded == true;
  }
}

class _RewardedDialog extends StatefulWidget {
  const _RewardedDialog({
    required this.creative,
    required this.onUserEarnedReward,
    this.videoBuilder,
  });

  final WekLoopAdCreative creative;
  final ValueChanged<WekLoopAdReward> onUserEarnedReward;
  final WekLoopVideoBuilder? videoBuilder;

  @override
  State<_RewardedDialog> createState() => _RewardedDialogState();
}

class _RewardedDialogState extends State<_RewardedDialog> {
  static const int _totalSeconds = 5;
  int _elapsedSeconds = 0;
  bool _rewardGranted = false;
  Timer? _timer;
  Timer? _impTimer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _elapsedSeconds += 1;
        if (_elapsedSeconds >= _totalSeconds && !_rewardGranted) {
          _rewardGranted = true;
          t.cancel();
          widget.onUserEarnedReward(
            WekLoopAdReward(
              type: 'wekloop_reward',
              amount: 1,
              adUnitId: widget.creative.adUnitId,
            ),
          );
        }
      });
    });
    _impTimer = Timer(const Duration(milliseconds: 1500), () {
      WekLoopAdsSdk.recordImpression(
        eventToken: widget.creative.eventToken,
        viewDurationMs: 1600,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _impTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.creative;
    const accent = Color(0xFF16C765);
    final remaining = (_totalSeconds - _elapsedSeconds).clamp(0, _totalSeconds);
    final progress = (_elapsedSeconds / _totalSeconds).clamp(0.0, 1.0);

    return Dialog(
      backgroundColor: const Color(0xFF0B0F14),
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: Colors.black54,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _rewardGranted
                      ? 'Reward Unlocked'
                      : 'Watch ${remaining}s to unlock reward',
                  style: TextStyle(
                    color: _rewardGranted ? accent : const Color(0xFFD4AF37),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(_rewardGranted),
                  style: TextButton.styleFrom(
                    backgroundColor: _rewardGranted ? accent : Colors.white12,
                    foregroundColor:
                        _rewardGranted ? const Color(0xFF06130B) : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    _rewardGranted ? 'Collect & Close' : 'Close (forfeit)',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation<Color>(accent),
          ),
          _AdMediaFrame(
            imageUrl: ad.imageUrl,
            playbackUrl: ad.playbackUrl,
            height: 240,
            videoBuilder: widget.videoBuilder,
            showVideoBadge: true,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ad.isTestMode
                      ? 'TEST REWARDED · WEKLOOP ADS'
                      : 'SPONSORED REWARDED · ${ad.advertiserName.toUpperCase()}',
                  style: const TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  ad.headline ?? ad.advertiserName,
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(ad.caption, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken);
                      final uri = Uri.tryParse(ad.destinationUrl);
                      if (uri != null && (uri.scheme == 'https' || uri.scheme == 'tel')) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: const Color(0xFF06130B),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(ad.ctaLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
