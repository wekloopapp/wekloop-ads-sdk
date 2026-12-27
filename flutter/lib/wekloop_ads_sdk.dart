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

  static String? _sanitizeHttpsUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri.toString();
  }

  static Uri? _sanitizeDestinationUri(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty) {
      return uri;
    }
    if (scheme == 'tel') {
      final number = trimmed.substring(4);
      final validTel = RegExp(r'^\+?[0-9][0-9\-\.\s\(\)]{4,22}$');
      if (!number.contains('*') &&
          !number.contains('#') &&
          !number.contains('%') &&
          validTel.hasMatch(number)) {
        return uri;
      }
    }
    return null;
  }

  static String _validateApiBaseUrl(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(cleaned);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw ArgumentError('Invalid WekLoop Ads API base URL.');
    }
    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final isLoopback = host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '10.0.2.2';
    if (scheme != 'https' && !(scheme == 'http' && isLoopback)) {
      throw ArgumentError('WekLoop Ads API base URL must use HTTPS.');
    }
    return cleaned;
  }

  static void initialize({
    required String apiKey,
    String apiBaseUrl = 'https://api.wekloop.com/v1',
    String? country,
    WekLoopVideoBuilder? videoBuilder,
  }) {
    _apiKey = apiKey.trim();
    _apiBaseUrl = _validateApiBaseUrl(apiBaseUrl);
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
    final res = await http
        .post(
          Uri.parse('$_apiBaseUrl$path'),
          headers: {
            'Content-Type': 'application/json',
            'x-wekloop-sdk-key': key,
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return {
        'ok': false,
        'fill': false,
        'reason': 'http_${res.statusCode}',
        'fallbackToAdMob': true,
      };
    }
    final decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return const {
      'ok': false,
      'fill': false,
      'reason': 'invalid_response',
      'fallbackToAdMob': true,
    };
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

  /// Verifies rewarded completion with the server and returns an HMAC-signed receipt.
  static Future<Map<String, dynamic>?> recordRewardComplete({
    required String eventToken,
    required int watchDurationMs,
    String? deviceId,
  }) async {
    try {
      final data = await _post('/ads-sdk/reward-complete', {
        'eventToken': eventToken,
        'watchDurationMs': watchDurationMs,
        if (deviceId != null) 'deviceId': deviceId,
      });
      if (data['verified'] != true) return null;
      return data;
    } catch (_) {
      return null;
    }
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
    final videoUrl = WekLoopAdsSdk._sanitizeHttpsUrl(widget.playbackUrl) ?? '';
    final posterUrl = WekLoopAdsSdk._sanitizeHttpsUrl(widget.imageUrl) ?? '';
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

const Color _kWekLoopAccent = Color(0xFF10B970);
const Color _kWekLoopAccentInk = Color(0xFF04140D);
const Color _kWekLoopObsidian = Color(0xFF09090B);
const Color _kWekLoopSurface = Color(0xFF111114);
const Duration _kPreloadTtl = Duration(minutes: 8);

class _CachedAdEntry {
  const _CachedAdEntry(this.creative, this.loadedAt);
  final WekLoopAdCreative creative;
  final DateTime loadedAt;

  bool get isValid => DateTime.now().difference(loadedAt) < _kPreloadTtl;
}

Future<void> _launchAdDestination(WekLoopAdCreative ad) async {
  await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken);
  final uri = WekLoopAdsSdk._sanitizeDestinationUri(ad.destinationUrl);
  if (uri != null) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

void _precacheCreativeImage(BuildContext? context, WekLoopAdCreative ad) {
  if (context == null || !context.mounted) return;
  final url = WekLoopAdsSdk._sanitizeHttpsUrl(ad.imageUrl);
  if (url == null) return;
  try {
    unawaited(precacheImage(NetworkImage(url), context).catchError((_) {}));
  } catch (_) {
    // Ignore precache failures.
  }
}

/// Full-bleed background stage for edge-to-edge Interstitial and Rewarded ads.
class _FullBleedAdStage extends StatefulWidget {
  const _FullBleedAdStage({
    required this.creative,
    this.videoBuilder,
  });

  final WekLoopAdCreative creative;
  final WekLoopVideoBuilder? videoBuilder;

  @override
  State<_FullBleedAdStage> createState() => _FullBleedAdStageState();
}

class _FullBleedAdStageState extends State<_FullBleedAdStage> {
  bool _muted = true;

  Widget _buildBrandedBackdrop() {
    final name = widget.creative.advertiserName.trim();
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'W';
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.15,
          colors: [
            Color(0xFF102A1E),
            _kWekLoopObsidian,
          ],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 160),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: _kWekLoopAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _kWekLoopAccent.withValues(alpha: 0.45),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: _kWekLoopAccent,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.creative.isTestMode) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0x26FFB800),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0x66FFB800)),
                  ),
                  child: const Text(
                    'TEST MODE · NON-BILLABLE',
                    style: TextStyle(
                      color: Color(0xFFFFB800),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.creative;
    final videoUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.playbackUrl) ?? '';
    final posterUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.imageUrl) ?? '';
    final builder = widget.videoBuilder ?? WekLoopAdsSdk.videoBuilder;
    final hasVideo = videoUrl.isNotEmpty && builder != null;
    final hasPoster = posterUrl.isNotEmpty;

    Widget media;
    if (hasVideo) {
      media = builder(context, videoUrl, hasPoster ? posterUrl : null, _muted);
    } else if (hasPoster) {
      media = Image.network(
        posterUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildBrandedBackdrop(),
      );
    } else {
      media = _buildBrandedBackdrop();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        media,
        // Top scrim so close/countdown controls stay legible on any creative.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment(0, -0.35),
                colors: [
                  Color(0xB8000000),
                  Color(0x00000000),
                ],
              ),
            ),
          ),
        ),
        // Bottom scrim for crisp advertiser info & CTA readability.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(0, 0.05),
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0xD909090B),
                  Color(0xFA09090B),
                ],
              ),
            ),
          ),
        ),
        if (hasVideo)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 58,
            right: 16,
            child: Material(
              color: const Color(0x99000000),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _muted = !_muted),
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Icon(
                    _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _buildAdvertiserFooter(BuildContext context, WekLoopAdCreative ad) {
  final name = ad.advertiserName.trim();
  final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'W';
  return SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _kWekLoopAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _kWekLoopAccent.withValues(alpha: 0.4),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: _kWekLoopAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ad.advertiserName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFA1A1AA),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ad.headline ?? ad.advertiserName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (ad.caption.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              ad.caption,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFD4D4D8),
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: () => _launchAdDestination(ad),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kWekLoopAccent,
                foregroundColor: _kWekLoopAccentInk,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ad.ctaLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Drop-in Banner or In-Feed slot with optional close (`×`) button,
/// visibility-aware auto-refresh (banners), fallback builder, and video hook.
class WekLoopAdSlot extends StatefulWidget {
  const WekLoopAdSlot({
    super.key,
    required this.adUnitId,
    this.fallbackBuilder,
    this.videoBuilder,
    this.darkMode = true,
    this.dismissible = true,
    this.onDismiss,
    this.enableAutoRefresh = true,
    this.refreshInterval = const Duration(seconds: 60),
    this.onFill,
    this.onNoFill,
  });

  final String adUnitId;
  final WidgetBuilder? fallbackBuilder;
  final WekLoopVideoBuilder? videoBuilder;
  final bool darkMode;
  final bool dismissible;
  final VoidCallback? onDismiss;
  final bool enableAutoRefresh;
  final Duration refreshInterval;
  final ValueChanged<WekLoopAdCreative>? onFill;
  final VoidCallback? onNoFill;

  @override
  State<WekLoopAdSlot> createState() => _WekLoopAdSlotState();
}

class _WekLoopAdSlotState extends State<WekLoopAdSlot>
    with WidgetsBindingObserver {
  WekLoopAdCreative? _creative;
  bool _loaded = false;
  bool _dismissed = false;
  Timer? _impTimer;
  Timer? _refreshTimer;
  bool _impSent = false;
  bool _isResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final life = WidgetsBinding.instance.lifecycleState;
    _isResumed = life == null || life == AppLifecycleState.resumed;
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    if (!_isResumed) {
      _impTimer?.cancel();
      _impTimer = null;
      _refreshTimer?.cancel();
      _refreshTimer = null;
    } else if (!_dismissed) {
      if (_creative != null && !_impSent && _impTimer == null) {
        _scheduleImpression(_creative!);
      }
      if (_creative != null) {
        _scheduleRefresh(_creative!);
      }
    }
  }

  void _scheduleImpression(WekLoopAdCreative ad) {
    if (!_isResumed || _impSent || _dismissed) return;
    final minMs =
        ad.format == 'interstitial' || ad.format == 'rewarded' ? 1500 : 1000;
    _impTimer?.cancel();
    _impTimer = Timer(Duration(milliseconds: minMs), () {
      if (!mounted || _impSent || !_isResumed || _dismissed) return;
      _impSent = true;
      WekLoopAdsSdk.recordImpression(
        eventToken: ad.eventToken,
        viewDurationMs: minMs,
      );
    });
  }

  void _scheduleRefresh(WekLoopAdCreative ad) {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    if (!widget.enableAutoRefresh || !_isResumed || _dismissed) return;
    if (ad.format != 'banner') return;
    final interval = widget.refreshInterval < const Duration(seconds: 30)
        ? const Duration(seconds: 30)
        : widget.refreshInterval;
    _refreshTimer = Timer(interval, () {
      if (!mounted || !_isResumed || _dismissed) return;
      _load(isRefresh: true);
    });
  }

  Future<void> _load({bool isRefresh = false}) async {
    final ad = await WekLoopAdsSdk.requestAd(adUnitId: widget.adUnitId);
    if (!mounted || _dismissed) return;
    if (isRefresh && ad == null) {
      // Keep the currently visible banner if a background refresh returns no-fill.
      if (_creative != null) _scheduleRefresh(_creative!);
      return;
    }
    setState(() {
      _creative = ad;
      _loaded = true;
      _impSent = false;
    });
    if (ad == null) {
      widget.onNoFill?.call();
      return;
    }
    widget.onFill?.call(ad);
    _scheduleImpression(ad);
    _scheduleRefresh(ad);
  }

  void _dismiss() {
    _impTimer?.cancel();
    _refreshTimer?.cancel();
    setState(() => _dismissed = true);
    widget.onDismiss?.call();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _impTimer?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed || !_loaded) return const SizedBox.shrink();
    final ad = _creative;
    if (ad == null) {
      return widget.fallbackBuilder?.call(context) ?? const SizedBox.shrink();
    }

    final bg = widget.darkMode ? _kWekLoopSurface : Colors.white;
    final fg = widget.darkMode ? const Color(0xFFFAFAFA) : const Color(0xFF09090B);
    final sub = widget.darkMode ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    final border = widget.darkMode ? Colors.white12 : const Color(0xFFE4E4E7);
    final closeColor = widget.darkMode ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);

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
        child: Stack(
          children: [
            Column(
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
                          color: _kWekLoopAccent,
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
                          onPressed: () => _launchAdDestination(ad),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _kWekLoopAccent,
                            foregroundColor: _kWekLoopAccentInk,
                            elevation: 0,
                          ),
                          child: Text(ad.ctaLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.dismissible)
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: widget.darkMode ? const Color(0x99000000) : const Color(0xE6FFFFFF),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _dismiss,
                    child: Tooltip(
                      message: 'Hide ad',
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: widget.darkMode ? Colors.white : const Color(0xFF09090B),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Compact Banner layout with optional × close button
    final sanitizedImg = WekLoopAdsSdk._sanitizeHttpsUrl(ad.imageUrl);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(10, 9, widget.dismissible ? 28 : 10, 9),
            child: Row(
              children: [
                if (sanitizedImg != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      sanitizedImg,
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: _kWekLoopAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'W',
                          style: TextStyle(
                            color: _kWekLoopAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _kWekLoopAccent,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                      Text(
                        ad.headline ?? ad.advertiserName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      if (ad.caption.trim().isNotEmpty)
                        Text(
                          ad.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: sub, fontSize: 11),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _launchAdDestination(ad),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kWekLoopAccent,
                    foregroundColor: _kWekLoopAccentInk,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: Text(
                    ad.ctaLabel,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          if (widget.dismissible)
            Positioned(
              top: 3,
              right: 3,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: _dismiss,
                child: Tooltip(
                  message: 'Hide ad',
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: closeColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Edge-to-edge full-screen Interstitial Ad with preload cache and circular 3s countdown ring.
class WekLoopInterstitialAd {
  WekLoopInterstitialAd._(this.creative);
  final WekLoopAdCreative creative;
  bool _consumed = false;

  static final Map<String, _CachedAdEntry> _cache = {};

  /// Checks whether a fresh preloaded interstitial is ready for [adUnitId].
  static bool isPreloaded(String adUnitId) {
    final entry = _cache[adUnitId];
    if (entry == null) return false;
    if (!entry.isValid) {
      _cache.remove(adUnitId);
      return false;
    }
    return true;
  }

  /// Preloads an interstitial ad (and optionally precaches its image) so [load] resolves in 0ms.
  static Future<bool> preload({
    required String adUnitId,
    String? country,
    BuildContext? context,
  }) async {
    if (isPreloaded(adUnitId)) return true;
    final ad = await WekLoopAdsSdk.requestAd(adUnitId: adUnitId, country: country);
    if (ad == null) return false;
    _cache[adUnitId] = _CachedAdEntry(ad, DateTime.now());
    _precacheCreativeImage(context, ad);
    return true;
  }

  static Future<WekLoopInterstitialAd?> load({
    required String adUnitId,
    String? country,
  }) async {
    final cached = _cache.remove(adUnitId);
    if (cached != null && cached.isValid) {
      return WekLoopInterstitialAd._(cached.creative);
    }
    final ad = await WekLoopAdsSdk.requestAd(adUnitId: adUnitId, country: country);
    if (ad == null) return null;
    return WekLoopInterstitialAd._(ad);
  }

  Future<void> show(
    BuildContext context, {
    WekLoopVideoBuilder? videoBuilder,
  }) async {
    if (_consumed) return;
    _consumed = true;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: _kWekLoopObsidian,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => _InterstitialFullScreen(
        creative: creative,
        videoBuilder: videoBuilder,
      ),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
}

class _InterstitialFullScreen extends StatefulWidget {
  const _InterstitialFullScreen({
    required this.creative,
    this.videoBuilder,
  });
  final WekLoopAdCreative creative;
  final WekLoopVideoBuilder? videoBuilder;

  @override
  State<_InterstitialFullScreen> createState() => _InterstitialFullScreenState();
}

class _InterstitialFullScreenState extends State<_InterstitialFullScreen>
    with WidgetsBindingObserver {
  static const int _totalSeconds = 3;
  int _secondsLeft = _totalSeconds;
  Timer? _timer;
  Timer? _impTimer;
  bool _isResumed = true;
  bool _impSent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final life = WidgetsBinding.instance.lifecycleState;
    _isResumed = life == null || life == AppLifecycleState.resumed;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (!_isResumed) return;
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) t.cancel();
    });
    _scheduleImpression();
  }

  void _scheduleImpression() {
    if (!_isResumed || _impSent) return;
    _impTimer?.cancel();
    _impTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || !_isResumed || _impSent) return;
      _impSent = true;
      WekLoopAdsSdk.recordImpression(
        eventToken: widget.creative.eventToken,
        viewDurationMs: 1600,
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    if (!_isResumed) {
      _impTimer?.cancel();
      _impTimer = null;
    } else if (!_impSent && _impTimer == null) {
      _scheduleImpression();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _impTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.creative;
    final canClose = _secondsLeft <= 0;
    final progress = ((_totalSeconds - _secondsLeft) / _totalSeconds).clamp(0.0, 1.0);

    return PopScope(
      canPop: canClose,
      child: Material(
        color: _kWekLoopObsidian,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _FullBleedAdStage(
              creative: ad,
              videoBuilder: widget.videoBuilder,
            ),
            // Top bar: label pill + circular countdown / close ×
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0x99000000),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Text(
                          ad.isTestMode ? 'TEST AD · WEKLOOP' : 'SPONSORED · WEKLOOP',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: canClose ? () => Navigator.of(context).pop() : null,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Color(0xB3000000),
                            shape: BoxShape.circle,
                          ),
                          child: canClose
                              ? const Icon(Icons.close_rounded, color: Colors.white, size: 20)
                              : Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: CircularProgressIndicator(
                                        value: progress,
                                        strokeWidth: 2.5,
                                        backgroundColor: Colors.white24,
                                        valueColor: const AlwaysStoppedAnimation<Color>(
                                          _kWekLoopAccent,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$_secondsLeft',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Bottom advertiser card & full-width CTA
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildAdvertiserFooter(context, ad),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reward granted when a viewer completes a Rewarded ad and the server verifies it.
class WekLoopAdReward {
  const WekLoopAdReward({
    required this.type,
    required this.amount,
    required this.adUnitId,
    this.eventToken,
    this.rewardReceipt,
  });

  final String type;
  final int amount;
  final String adUnitId;
  final String? eventToken;
  final String? rewardReceipt;
}

/// Edge-to-edge full-screen Rewarded Ad with preload cache, top progress bar,
/// early-exit confirmation, and single server-verified reward callback.
class WekLoopRewardedAd {
  WekLoopRewardedAd._(this.creative);
  final WekLoopAdCreative creative;
  bool _consumed = false;

  static final Map<String, _CachedAdEntry> _cache = {};

  /// Checks whether a fresh preloaded rewarded ad is ready for [adUnitId].
  static bool isPreloaded(String adUnitId) {
    final entry = _cache[adUnitId];
    if (entry == null) return false;
    if (!entry.isValid) {
      _cache.remove(adUnitId);
      return false;
    }
    return true;
  }

  /// Preloads a rewarded ad (and optionally precaches its image) so [load] resolves in 0ms.
  static Future<bool> preload({
    required String adUnitId,
    String? country,
    String? deviceId,
    BuildContext? context,
  }) async {
    if (isPreloaded(adUnitId)) return true;
    final ad = await WekLoopAdsSdk.requestAd(
      adUnitId: adUnitId,
      country: country,
      deviceId: deviceId,
    );
    if (ad == null) return false;
    _cache[adUnitId] = _CachedAdEntry(ad, DateTime.now());
    _precacheCreativeImage(context, ad);
    return true;
  }

  static Future<WekLoopRewardedAd?> load({
    required String adUnitId,
    String? country,
    String? deviceId,
  }) async {
    final cached = _cache.remove(adUnitId);
    if (cached != null && cached.isValid) {
      return WekLoopRewardedAd._(cached.creative);
    }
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
    String? deviceId,
  }) async {
    if (_consumed) return false;
    _consumed = true;
    final rewarded = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: _kWekLoopObsidian,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => _RewardedFullScreen(
        creative: creative,
        onUserEarnedReward: onUserEarnedReward,
        videoBuilder: videoBuilder,
        deviceId: deviceId,
      ),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    );
    return rewarded == true;
  }
}

class _RewardedFullScreen extends StatefulWidget {
  const _RewardedFullScreen({
    required this.creative,
    required this.onUserEarnedReward,
    this.videoBuilder,
    this.deviceId,
  });

  final WekLoopAdCreative creative;
  final ValueChanged<WekLoopAdReward> onUserEarnedReward;
  final WekLoopVideoBuilder? videoBuilder;
  final String? deviceId;

  @override
  State<_RewardedFullScreen> createState() => _RewardedFullScreenState();
}

class _RewardedFullScreenState extends State<_RewardedFullScreen>
    with WidgetsBindingObserver {
  static const int _totalSeconds = 5;
  int _elapsedSeconds = 0;
  bool _rewardGranted = false;
  bool _verifyingReward = false;
  bool _impSent = false;
  bool _isResumed = true;
  bool _showExitPrompt = false;
  late final DateTime _openedAt;
  Timer? _timer;
  Timer? _impTimer;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    WidgetsBinding.instance.addObserver(this);
    final life = WidgetsBinding.instance.lifecycleState;
    _isResumed = life == null || life == AppLifecycleState.resumed;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (!_isResumed || _showExitPrompt) return;
      setState(() {
        _elapsedSeconds += 1;
      });
      if (_elapsedSeconds >= _totalSeconds && !_rewardGranted && !_verifyingReward) {
        t.cancel();
        _verifyAndGrantReward();
      }
    });
    _scheduleImpression();
  }

  Future<void> _verifyAndGrantReward() async {
    if (_verifyingReward || _rewardGranted) return;
    setState(() => _verifyingReward = true);
    final watchMs = DateTime.now().difference(_openedAt).inMilliseconds;
    final res = await WekLoopAdsSdk.recordRewardComplete(
      eventToken: widget.creative.eventToken,
      watchDurationMs: watchMs < 5000 ? 5000 : watchMs,
      deviceId: widget.deviceId,
    );
    if (!mounted) return;
    if (res != null && res['verified'] == true) {
      final rawReceipt = res['rewardReceipt'];
      final receipt = rawReceipt is Map
          ? rawReceipt['token'] as String?
          : rawReceipt as String?;
      setState(() {
        _verifyingReward = false;
        _rewardGranted = true;
      });
      widget.onUserEarnedReward(
        WekLoopAdReward(
          type: 'wekloop_reward',
          amount: 1,
          adUnitId: widget.creative.adUnitId,
          eventToken: widget.creative.eventToken,
          rewardReceipt: receipt,
        ),
      );
      return;
    }
    setState(() => _verifyingReward = false);
  }

  void _scheduleImpression() {
    if (!_isResumed || _impSent) return;
    _impTimer?.cancel();
    _impTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || !_isResumed || _impSent) return;
      _impSent = true;
      WekLoopAdsSdk.recordImpression(
        eventToken: widget.creative.eventToken,
        viewDurationMs: 1600,
        deviceId: widget.deviceId,
      );
    });
  }

  void _handleCloseTap() {
    if (_rewardGranted) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _showExitPrompt = true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    if (!_isResumed) {
      _impTimer?.cancel();
      _impTimer = null;
    } else if (!_impSent && _impTimer == null) {
      _scheduleImpression();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _impTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.creative;
    final remaining = (_totalSeconds - _elapsedSeconds).clamp(0, _totalSeconds);
    final progress = (_elapsedSeconds / _totalSeconds).clamp(0.0, 1.0);
    final statusLabel = _rewardGranted
        ? 'Reward unlocked'
        : _verifyingReward
            ? 'Verifying reward...'
            : remaining == 0
                ? 'Reward not verified'
                : 'Reward in ${remaining}s';

    return PopScope(
      canPop: _rewardGranted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_rewardGranted) {
          setState(() => _showExitPrompt = true);
        }
      },
      child: Material(
        color: _kWekLoopObsidian,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _FullBleedAdStage(
              creative: ad,
              videoBuilder: widget.videoBuilder,
            ),
            // Top progress bar + status pill + close ×
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(_kWekLoopAccent),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _rewardGranted
                                        ? _kWekLoopAccent.withValues(alpha: 0.22)
                                        : const Color(0x99000000),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: _rewardGranted
                                          ? _kWekLoopAccent.withValues(alpha: 0.55)
                                          : Colors.white12,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_rewardGranted) ...[
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 13,
                                          color: _kWekLoopAccent,
                                        ),
                                        const SizedBox(width: 5),
                                      ],
                                      Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: _rewardGranted
                                              ? _kWekLoopAccent
                                              : Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (ad.isTestMode)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x99000000),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(color: const Color(0x66FFB800)),
                                    ),
                                    child: const Text(
                                      'TEST MODE',
                                      style: TextStyle(
                                        color: Color(0xFFFFB800),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _handleCloseTap,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _rewardGranted
                                    ? _kWekLoopAccent
                                    : const Color(0xB3000000),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                color: _rewardGranted ? _kWekLoopAccentInk : Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Bottom advertiser card & full-width CTA
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildAdvertiserFooter(context, ad),
            ),
            // Inline early-exit confirmation overlay
            if (_showExitPrompt)
              Container(
                color: const Color(0xB8000000),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _kWekLoopSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Close without reward?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        remaining > 0
                            ? 'Watch $remaining more second${remaining == 1 ? '' : 's'} to unlock your reward.'
                            : 'Your reward has not finished verifying yet.',
                        style: const TextStyle(
                          color: Color(0xFFA1A1AA),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => setState(() => _showExitPrompt = false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kWekLoopAccent,
                          foregroundColor: _kWekLoopAccentInk,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Keep watching',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text(
                          'Close ad',
                          style: TextStyle(
                            color: Color(0xFFA1A1AA),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
