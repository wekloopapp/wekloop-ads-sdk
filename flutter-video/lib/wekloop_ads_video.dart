library wekloop_ads_video;

// Optional companion native video player for WekLoop Ads SDK (Flutter).
// Download alongside wekloop_ads_sdk.dart:
//   https://api.wekloop.com/v1/ads-sdk/wekloop_ads_video.dart
//
// Add to your pubspec.yaml:
//   dependencies:
//     video_player: ^2.9.2
//
// Wire once on startup:
//   WekLoopAdsSdk.initialize(
//     apiKey: 'wk_pub_YOUR_KEY',
//     videoBuilder: WekLoopNativeVideoPlayer.builder,
//   );

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class WekLoopNativeVideoPlayer extends StatefulWidget {
  const WekLoopNativeVideoPlayer({
    super.key,
    required this.playbackUrl,
    this.posterUrl,
    this.muted = true,
  });

  final String playbackUrl;
  final String? posterUrl;
  final bool muted;

  /// Ready-to-pass `WekLoopVideoBuilder` callback for `WekLoopAdsSdk.initialize`,
  /// `WekLoopAdSlot`, `WekLoopInterstitialAd.show`, and `WekLoopRewardedAd.show`.
  static Widget builder(
    BuildContext context,
    String playbackUrl,
    String? posterUrl,
    bool muted,
  ) {
    return WekLoopNativeVideoPlayer(
      playbackUrl: playbackUrl,
      posterUrl: posterUrl,
      muted: muted,
    );
  }

  @override
  State<WekLoopNativeVideoPlayer> createState() =>
      _WekLoopNativeVideoPlayerState();
}

class _WekLoopNativeVideoPlayerState extends State<WekLoopNativeVideoPlayer> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;
  double? _posterAspectRatio;
  ImageStream? _posterStream;
  ImageStreamListener? _posterListener;

  @override
  void initState() {
    super.initState();
    _resolvePosterDimensions();
    _initController();
  }

  String? _validHttpsUrl(String? raw) {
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

  void _detachPosterListener() {
    if (_posterStream != null && _posterListener != null) {
      _posterStream!.removeListener(_posterListener!);
    }
    _posterStream = null;
    _posterListener = null;
  }

  void _resolvePosterDimensions() {
    _detachPosterListener();
    final posterUrl = _validHttpsUrl(widget.posterUrl);
    if (posterUrl == null) {
      _posterAspectRatio = null;
      return;
    }
    final stream = NetworkImage(posterUrl).resolve(const ImageConfiguration());
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (mounted && w > 0 && h > 0) {
          setState(() => _posterAspectRatio = w / h);
        }
      },
      onError: (_, __) {},
    );
    _posterStream = stream;
    _posterListener = listener;
    stream.addListener(listener);
  }

  Future<void> _initController() async {
    final validUrl = _validHttpsUrl(widget.playbackUrl);
    if (validUrl == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }

    final controller = VideoPlayerController.networkUrl(Uri.parse(validUrl));
    _controller = controller;

    try {
      await controller.initialize();
      if (!mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(widget.muted ? 0.0 : 1.0);
      await controller.play();
      if (!mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      setState(() {
        _ready = true;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || _controller != controller) {
        await controller.dispose();
        return;
      }
      setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant WekLoopNativeVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posterUrl != widget.posterUrl) {
      _posterAspectRatio = null;
      _resolvePosterDimensions();
    }
    if (oldWidget.playbackUrl != widget.playbackUrl) {
      final prev = _controller;
      _controller = null;
      _ready = false;
      _failed = false;
      prev?.dispose();
      _initController();
      return;
    }
    if (oldWidget.muted != widget.muted) {
      _controller?.setVolume(widget.muted ? 0.0 : 1.0);
    }
  }

  @override
  void dispose() {
    _detachPosterListener();
    _controller?.dispose();
    super.dispose();
  }

  Widget _buildAdaptiveMediaStage({
    required BoxConstraints constraints,
    required double? mediaAspectRatio,
    required Widget child,
    required String? validPosterUrl,
  }) {
    final containerAr = constraints.maxHeight > 0
        ? constraints.maxWidth / constraints.maxHeight
        : (9 / 16);
    final useLetterboxStage = mediaAspectRatio != null
        ? (mediaAspectRatio > 1.05 && containerAr < 1.0) ||
            (mediaAspectRatio < 0.95 && containerAr > 1.15)
        : containerAr < 1.0;

    if (useLetterboxStage) {
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (validPosterUrl != null) ...[
            Image.network(
              validPosterUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: const ColoredBox(color: Color(0x66000000)),
              ),
            ),
          ],
          Center(
            child: mediaAspectRatio != null && mediaAspectRatio > 0
                ? AspectRatio(aspectRatio: mediaAspectRatio, child: child)
                : child,
          ),
        ],
      );
    }

    return child;
  }

  Widget _buildPosterFallback(BoxConstraints constraints, String? validPosterUrl) {
    if (validPosterUrl != null) {
      final containerAr = constraints.maxHeight > 0
          ? constraints.maxWidth / constraints.maxHeight
          : (9 / 16);
      final useLetterboxStage = _posterAspectRatio != null
          ? (_posterAspectRatio! > 1.05 && containerAr < 1.0) ||
              (_posterAspectRatio! < 0.95 && containerAr > 1.15)
          : containerAr < 1.0;

      return _buildAdaptiveMediaStage(
        constraints: constraints,
        mediaAspectRatio: _posterAspectRatio,
        validPosterUrl: validPosterUrl,
        child: Image.network(
          validPosterUrl,
          fit: useLetterboxStage ? BoxFit.contain : BoxFit.cover,
          width: useLetterboxStage ? null : double.infinity,
          height: useLetterboxStage ? null : double.infinity,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: Color(0xFF0B0F14),
            child: Center(
              child: Icon(
                Icons.play_circle_outline_rounded,
                color: Colors.white54,
                size: 36,
              ),
            ),
          ),
        ),
      );
    }
    return const ColoredBox(
      color: Color(0xFF0B0F14),
      child: Center(
        child: Icon(
          Icons.play_circle_outline_rounded,
          color: Colors.white54,
          size: 36,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validPosterUrl = _validHttpsUrl(widget.posterUrl);
    return LayoutBuilder(
      builder: (context, constraints) {
        final controller = _controller;
        if (_failed || !_ready || controller == null) {
          return _buildPosterFallback(constraints, validPosterUrl);
        }

        final size = controller.value.size;
        if (size.width <= 0 || size.height <= 0) {
          return _buildPosterFallback(constraints, validPosterUrl);
        }

        final videoAr = controller.value.aspectRatio > 0
            ? controller.value.aspectRatio
            : size.width / size.height;
        final containerAr = constraints.maxHeight > 0
            ? constraints.maxWidth / constraints.maxHeight
            : (9 / 16);
        final useLetterboxStage = (videoAr > 1.05 && containerAr < 1.0) ||
            (videoAr < 0.95 && containerAr > 1.15);

        if (useLetterboxStage) {
          return _buildAdaptiveMediaStage(
            constraints: constraints,
            mediaAspectRatio: videoAr,
            validPosterUrl: validPosterUrl,
            child: VideoPlayer(controller),
          );
        }

        return SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: VideoPlayer(controller),
            ),
          ),
        );
      },
    );
  }
}
