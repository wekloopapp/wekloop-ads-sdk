library wekloop_ads_sdk;

import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, kIsWeb, visibleForTesting;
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
    this.callToAction,
    this.aspectRatio,
    this.androidStoreUrl,
    this.iosStoreUrl,
    this.rewardDurationSeconds,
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
  final String? callToAction;
  final String? aspectRatio;
  final String? androidStoreUrl;
  final String? iosStoreUrl;
  final int? rewardDurationSeconds;
  final String ctaLabel;
  final String destinationUrl;

  /// Resolves the device-matched store URL (iOS prefers App Store, Android prefers Google Play).
  String resolveDestinationUrl(TargetPlatform platform) {
    final androidUrl = (androidStoreUrl ?? '').trim();
    final iosUrl = (iosStoreUrl ?? '').trim();
    if (platform == TargetPlatform.iOS) {
      if (iosUrl.isNotEmpty) return iosUrl;
      if (androidUrl.isNotEmpty) return androidUrl;
      return destinationUrl;
    }
    if (androidUrl.isNotEmpty) return androidUrl;
    if (iosUrl.isNotEmpty) return iosUrl;
    return destinationUrl;
  }

  /// Returns `'App Store'` or `'Google Play'` when store URLs are configured.
  String? resolveStoreName(TargetPlatform platform) {
    final androidUrl = (androidStoreUrl ?? '').trim();
    final iosUrl = (iosStoreUrl ?? '').trim();
    if (androidUrl.isEmpty && iosUrl.isEmpty) return null;
    final useIos =
        platform == TargetPlatform.iOS ? iosUrl.isNotEmpty : androidUrl.isEmpty;
    return useIos ? 'App Store' : 'Google Play';
  }

  factory WekLoopAdCreative.fromResponse(Map<String, dynamic> json) {
    final c = Map<String, dynamic>.from(json['creative'] as Map? ?? const {});
    final callToAction = c['callToAction'] as String?;
    final rawCtaLabel = (c['ctaLabel'] as String?) ?? 'Learn More';
    final normalizedCtaLabel =
        rawCtaLabel.trim().toLowerCase() == 'download app' ||
                callToAction == 'download_app'
            ? 'Install Now'
            : rawCtaLabel;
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
      callToAction: callToAction,
      aspectRatio: c['aspectRatio'] as String?,
      androidStoreUrl: c['androidStoreUrl'] as String?,
      iosStoreUrl: c['iosStoreUrl'] as String?,
      rewardDurationSeconds: (c['rewardDurationSeconds'] as num?)?.round(),
      ctaLabel: normalizedCtaLabel,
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
  static final ValueNotifier<int> _initVersion = ValueNotifier<int>(0);

  static bool get isInitialized => _apiKey != null && _apiKey!.isNotEmpty;

  @visibleForTesting
  static void resetForTesting() {
    _apiKey = null;
    _apiBaseUrl = 'https://api.wekloop.com/v1';
    _country = null;
    _videoBuilder = null;
    _initVersion.value = 0;
  }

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
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw ArgumentError('WekLoopAdsSdk.initialize requires a non-empty apiKey.');
    }
    _apiKey = trimmedKey;
    _apiBaseUrl = _validateApiBaseUrl(apiBaseUrl);
    _country = country?.trim().toUpperCase();
    _videoBuilder = videoBuilder;
    _initVersion.value = _initVersion.value + 1;
  }

  static String _detectClientPlatform() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      default:
        return 'other';
    }
  }

  static Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final key = _apiKey;
    if (key == null || key.isEmpty) {
      throw StateError('Call WekLoopAdsSdk.initialize(apiKey: ...) first.');
    }
    final req = http.Request('POST', Uri.parse('$_apiBaseUrl$path'))
      ..followRedirects = false
      ..headers.addAll({
        'Content-Type': 'application/json',
        'x-wekloop-sdk-key': key,
        'x-wekloop-platform': _detectClientPlatform(),
      })
      ..body = jsonEncode(body);
    final client = http.Client();
    http.Response res;
    try {
      final streamed = await client.send(req).timeout(const Duration(seconds: 8));
      res = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 8));
    } finally {
      client.close();
    }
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
    if (!isInitialized) {
      if (kDebugMode) {
        debugPrint(
          '[WekLoopAdsSdk] requestAd($adUnitId) skipped: call WekLoopAdsSdk.initialize(apiKey: "wk_pub_...") first.',
        );
      }
      return null;
    }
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
    String? userId,
    String? customData,
  }) async {
    try {
      final data = await _post('/ads-sdk/reward-complete', {
        'eventToken': eventToken,
        'watchDurationMs': watchDurationMs,
        if (deviceId != null) 'deviceId': deviceId,
        if (userId != null && userId.trim().isNotEmpty) 'userId': userId.trim(),
        if (customData != null && customData.trim().isNotEmpty) 'customData': customData.trim(),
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
          errorBuilder: (_, __, ___) => Container(
            height: widget.height,
            width: double.infinity,
            color: const Color(0xFF14181F),
            alignment: Alignment.center,
            child: const Icon(
              Icons.broken_image_outlined,
              color: Colors.white38,
              size: 24,
            ),
          ),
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

Future<void> _launchAdDestination(
  BuildContext context,
  WekLoopAdCreative ad,
) async {
  final platform = Theme.of(context).platform;
  await WekLoopAdsSdk.recordClick(eventToken: ad.eventToken);
  final uri = WekLoopAdsSdk._sanitizeDestinationUri(
    ad.resolveDestinationUrl(platform),
  );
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

double? _parseAspectRatioHint(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final parts = trimmed.split(':');
  if (parts.length == 2) {
    final w = double.tryParse(parts[0].trim());
    final h = double.tryParse(parts[1].trim());
    if (w != null && h != null && w > 0 && h > 0) {
      return w / h;
    }
  }
  final parsed = double.tryParse(trimmed);
  if (parsed != null && parsed > 0) return parsed;
  return null;
}

class _AdaptiveFullBleedImage extends StatefulWidget {
  const _AdaptiveFullBleedImage({
    required this.imageUrl,
    required this.fallback,
    this.aspectRatioHint,
  });

  final String imageUrl;
  final Widget fallback;
  final String? aspectRatioHint;

  @override
  State<_AdaptiveFullBleedImage> createState() =>
      _AdaptiveFullBleedImageState();
}

class _AdaptiveFullBleedImageState extends State<_AdaptiveFullBleedImage> {
  double? _resolvedAspectRatio;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  @override
  void initState() {
    super.initState();
    _resolveImageDimensions();
  }

  @override
  void didUpdateWidget(covariant _AdaptiveFullBleedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _detachImageListener();
      _resolvedAspectRatio = null;
      _resolveImageDimensions();
    }
  }

  void _detachImageListener() {
    if (_imageStream != null && _imageListener != null) {
      _imageStream!.removeListener(_imageListener!);
    }
    _imageStream = null;
    _imageListener = null;
  }

  void _resolveImageDimensions() {
    final stream = NetworkImage(widget.imageUrl).resolve(const ImageConfiguration());
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (mounted && w > 0 && h > 0) {
          setState(() => _resolvedAspectRatio = w / h);
        }
      },
      onError: (_, __) {},
    );
    _imageStream = stream;
    _imageListener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    _detachImageListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = _resolvedAspectRatio ?? _parseAspectRatioHint(widget.aspectRatioHint);
    return LayoutBuilder(
      builder: (context, constraints) {
        final containerAr = constraints.maxHeight > 0
            ? constraints.maxWidth / constraints.maxHeight
            : (9 / 16);
        final useLetterboxStage = ar != null
            ? ((ar > containerAr ? ar / containerAr : containerAr / ar) > 1.35)
            : containerAr < 1.0;

        if (useLetterboxStage) {
          final foreground = Image.network(
            widget.imageUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => widget.fallback,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              Image.network(
                widget.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: const ColoredBox(color: Color(0x66000000)),
                ),
              ),
              Padding(
                padding: containerAr < 1.0
                    ? const EdgeInsets.only(top: 56, bottom: 170)
                    : EdgeInsets.zero,
                child: Align(
                  alignment: containerAr < 1.0
                      ? const Alignment(0, -0.14)
                      : Alignment.center,
                  child: ar != null && ar > 0
                      ? AspectRatio(aspectRatio: ar, child: foreground)
                      : foreground,
                ),
              ),
            ],
          );
        }

        return Image.network(
          widget.imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => widget.fallback,
        );
      },
    );
  }
}

/// Full-bleed background stage for edge-to-edge Interstitial and Rewarded ads.
class _FullBleedAdStage extends StatelessWidget {
  const _FullBleedAdStage({
    required this.creative,
    required this.muted,
    this.videoBuilder,
  });

  final WekLoopAdCreative creative;
  final bool muted;
  final WekLoopVideoBuilder? videoBuilder;

  Widget _buildBrandedBackdrop() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0E1412),
            _kWekLoopObsidian,
          ],
        ),
      ),
      child: creative.isTestMode
          ? Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 140),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Test Mode',
                    style: TextStyle(
                      color: Color(0xFFFFB800),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ad = creative;
    final videoUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.playbackUrl) ?? '';
    final posterUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.imageUrl) ?? '';
    final builder = videoBuilder ?? WekLoopAdsSdk.videoBuilder;
    final hasVideo = videoUrl.isNotEmpty && builder != null;
    final hasPoster = posterUrl.isNotEmpty;

    Widget media;
    if (hasVideo) {
      media = builder(context, videoUrl, hasPoster ? posterUrl : null, muted);
    } else if (hasPoster) {
      media = _AdaptiveFullBleedImage(
        imageUrl: posterUrl,
        aspectRatioHint: ad.aspectRatio,
        fallback: _buildBrandedBackdrop(),
      );
    } else {
      media = _buildBrandedBackdrop();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        media,
        // Subtle top scrim so close/countdown/mute controls stay legible without dimming center video.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment(0, -0.45),
                colors: [
                  Color(0x99000000),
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
                begin: Alignment(0, 0.25),
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0xB3000000),
                  Color(0xE6000000),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _buildAdvertiserFooter(BuildContext context, WekLoopAdCreative ad) {
  const textShadows = [
    Shadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 1)),
  ];
  final advertiserName = ad.advertiserName.trim();
  final trimmedHeadline = (ad.headline ?? '').trim();
  final showHeadline = trimmedHeadline.isNotEmpty &&
      trimmedHeadline.toLowerCase() != advertiserName.toLowerCase();
  final trimmedCaption = ad.caption.trim();

  final ctaLower = ad.ctaLabel.trim().toLowerCase();
  final destLower = ad.destinationUrl.trim().toLowerCase();
  final isWhatsApp = ad.callToAction == 'chat_on_whatsapp' ||
      destLower.contains('wa.me') ||
      destLower.contains('whatsapp.com');
  final isCall =
      ad.callToAction == 'call_now' || destLower.startsWith('tel:');
  final isAppInstall =
      ad.callToAction == 'download_app' || ctaLower.contains('install');

  final buttonBg = isWhatsApp ? const Color(0xFF25D366) : Colors.white;
  final buttonFg =
      isWhatsApp ? const Color(0xFF0B141A) : const Color(0xFF0B1115);
  final IconData? leadingIcon = isWhatsApp
      ? Icons.chat_rounded
      : isCall
          ? Icons.call_rounded
          : isAppInstall
              ? Icons.download_rounded
              : null;

  return SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            advertiserName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              shadows: textShadows,
            ),
          ),
          if (showHeadline) ...[
            const SizedBox(height: 5),
            Text(
              trimmedHeadline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                shadows: textShadows,
              ),
            ),
          ],
          if (trimmedCaption.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              trimmedCaption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.86),
                fontSize: 13,
                height: 1.35,
                shadows: textShadows,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Builder(
            builder: (context) {
              final storeName = ad.resolveStoreName(Theme.of(context).platform);
              final isIosStore = storeName == 'App Store';
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Sponsored',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (storeName != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        '·',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          shadows: textShadows,
                        ),
                      ),
                    ),
                    Icon(
                      isIosStore ? Icons.apple_rounded : Icons.shop_rounded,
                      size: 12.5,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        storeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          shadows: textShadows,
                        ),
                      ),
                    ),
                  ],
                  if (ad.isTestMode) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Test Ad',
                        style: TextStyle(
                          color: Color(0xFFFFB800),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              onPressed: () => _launchAdDestination(context, ad),
              style: FilledButton.styleFrom(
                backgroundColor: buttonBg,
                foregroundColor: buttonFg,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leadingIcon != null) ...[
                    Icon(leadingIcon, size: 17),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      ad.ctaLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 18),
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
  Timer? _initWaitTimer;
  bool _impSent = false;
  bool _isResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final life = WidgetsBinding.instance.lifecycleState;
    _isResumed = life == null || life == AppLifecycleState.resumed;
    WekLoopAdsSdk._initVersion.addListener(_onSdkInitialized);
    if (WekLoopAdsSdk.isInitialized) {
      _load();
    } else {
      _initWaitTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted || _dismissed || _loaded || WekLoopAdsSdk.isInitialized) {
          return;
        }
        setState(() => _loaded = true);
        widget.onNoFill?.call();
      });
    }
  }

  void _onSdkInitialized() {
    if (!mounted || _dismissed || !WekLoopAdsSdk.isInitialized) return;
    _initWaitTimer?.cancel();
    _initWaitTimer = null;
    if (_creative == null) {
      _load();
    }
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

  bool _isVisibleInViewport() {
    if (!mounted) return false;
    final renderObj = context.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.attached || !renderObj.hasSize) {
      return false;
    }
    final size = renderObj.size;
    if (size.width < 32 || size.height < 32) return false;
    final offset = renderObj.localToGlobal(Offset.zero);
    final widgetRect = offset & size;
    final viewportSize = MediaQuery.maybeSizeOf(context);
    if (viewportSize == null || viewportSize.isEmpty) return false;
    final viewportRect = Offset.zero & viewportSize;
    final intersection = widgetRect.intersect(viewportRect);
    if (intersection.isEmpty) return false;
    final visibleArea = intersection.width * intersection.height;
    final totalArea = size.width * size.height;
    return totalArea > 0 && visibleArea / totalArea >= 0.5;
  }

  void _scheduleImpression(WekLoopAdCreative ad) {
    if (!_isResumed || _impSent || _dismissed) return;
    final minMs =
        ad.format == 'interstitial' || ad.format == 'rewarded' ? 1500 : 1000;
    _impTimer?.cancel();
    _impTimer = Timer(Duration(milliseconds: minMs), () {
      if (!mounted || _impSent || !_isResumed || _dismissed) return;
      if (!_isVisibleInViewport()) {
        _scheduleImpression(ad);
        return;
      }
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
    _initWaitTimer?.cancel();
    _initWaitTimer = null;
    setState(() => _dismissed = true);
    widget.onDismiss?.call();
  }

  @override
  void dispose() {
    WekLoopAdsSdk._initVersion.removeListener(_onSdkInitialized);
    WidgetsBinding.instance.removeObserver(this);
    _impTimer?.cancel();
    _refreshTimer?.cancel();
    _initWaitTimer?.cancel();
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
        ? 'Test Ad'
        : 'Sponsored · ${ad.advertiserName}';

    if (ad.format == 'native_card') {
      final trimmedHeadline = (ad.headline ?? '').trim();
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
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: sub,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (trimmedHeadline.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          trimmedHeadline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: fg, fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ],
                      if (ad.caption.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ad.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: sub, fontSize: 12.5),
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: FilledButton(
                          onPressed: () => _launchAdDestination(context, ad),
                          style: FilledButton.styleFrom(
                            backgroundColor: widget.darkMode ? Colors.white : const Color(0xFF09090B),
                            foregroundColor: widget.darkMode ? const Color(0xFF0B1115) : Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(ad.ctaLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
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
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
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
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: sub,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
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
                FilledButton(
                  onPressed: () => _launchAdDestination(context, ad),
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.darkMode ? Colors.white : const Color(0xFF09090B),
                    foregroundColor: widget.darkMode ? const Color(0xFF0B1115) : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: Text(
                    ad.ctaLabel,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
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
  bool _muted = false;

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
    final videoUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.playbackUrl) ?? '';
    final builder = widget.videoBuilder ?? WekLoopAdsSdk.videoBuilder;
    final hasVideo = videoUrl.isNotEmpty && builder != null;

    return PopScope(
      canPop: canClose,
      child: Material(
        color: _kWekLoopObsidian,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _FullBleedAdStage(
              creative: ad,
              muted: _muted,
              videoBuilder: widget.videoBuilder,
            ),
            // Top bar: optional Test Ad pill + neatly aligned mute & close/countdown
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
                      if (ad.isTestMode)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Test Ad',
                            style: TextStyle(
                              color: Color(0xFFFFB800),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (hasVideo) ...[
                            Material(
                              color: const Color(0x99000000),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => setState(() => _muted = !_muted),
                                child: SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Icon(
                                    _muted
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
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
  int get _totalSeconds {
    final serverSeconds = widget.creative.rewardDurationSeconds;
    if (serverSeconds != null && serverSeconds > 0) {
      return serverSeconds.clamp(5, 30);
    }
    if (widget.creative.isTestMode) return 5;
    final videoUrl =
        WekLoopAdsSdk._sanitizeHttpsUrl(widget.creative.playbackUrl) ?? '';
    final hasVideo = videoUrl.isNotEmpty &&
        (widget.videoBuilder ?? WekLoopAdsSdk.videoBuilder) != null;
    return hasVideo ? 15 : 10;
  }

  int _elapsedSeconds = 0;
  bool _rewardGranted = false;
  bool _verifyingReward = false;
  bool _impSent = false;
  bool _isResumed = true;
  bool _showExitPrompt = false;
  bool _muted = false;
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
    final minMs = _totalSeconds * 1000;
    final res = await WekLoopAdsSdk.recordRewardComplete(
      eventToken: widget.creative.eventToken,
      watchDurationMs: watchMs < minMs ? minMs : watchMs,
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
    final videoUrl = WekLoopAdsSdk._sanitizeHttpsUrl(ad.playbackUrl) ?? '';
    final builder = widget.videoBuilder ?? WekLoopAdsSdk.videoBuilder;
    final hasVideo = videoUrl.isNotEmpty && builder != null;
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
              muted: _muted,
              videoBuilder: widget.videoBuilder,
            ),
            // Top progress bar + status pill + mute/close
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: SizedBox(
                          height: 3,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0x38FFFFFF)),
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(end: progress),
                                duration: const Duration(milliseconds: 950),
                                curve: Curves.linear,
                                builder: (_, animatedValue, __) =>
                                    FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: animatedValue.clamp(0.0, 1.0),
                                  child: const ColoredBox(color: Color(0xB8FFFFFF)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
                                if (_rewardGranted)
                                  const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 14,
                                        color: _kWekLoopAccent,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Reward unlocked',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black54,
                                              blurRadius: 4,
                                              offset: Offset(0, 1),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x99000000),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      statusLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                if (ad.isTestMode)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'Test Ad',
                                      style: TextStyle(
                                        color: Color(0xFFFFB800),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasVideo) ...[
                                Material(
                                  color: const Color(0x99000000),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => setState(() => _muted = !_muted),
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Icon(
                                        _muted
                                            ? Icons.volume_off_rounded
                                            : Icons.volume_up_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              GestureDetector(
                                onTap: _handleCloseTap,
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: const BoxDecoration(
                                    color: Color(0x99000000),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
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
