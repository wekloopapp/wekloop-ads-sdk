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

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    final uri = Uri.tryParse(widget.playbackUrl.trim());
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      if (mounted) setState(() => _failed = true);
      return;
    }

    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;

    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(widget.muted ? 0.0 : 1.0);
      await controller.play();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  void didUpdateWidget(covariant WekLoopNativeVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    _controller?.dispose();
    super.dispose();
  }

  Widget _buildPosterFallback() {
    final poster = widget.posterUrl?.trim() ?? '';
    if (poster.isNotEmpty) {
      return Image.network(
        poster,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    return const ColoredBox(
      color: Color(0xFF0B0F14),
      child: Center(
        child: Icon(Icons.play_circle_outline_rounded, color: Colors.white54, size: 36),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || !_ready || controller == null) {
      return _buildPosterFallback();
    }

    final size = controller.value.size;
    if (size.width <= 0 || size.height <= 0) {
      return _buildPosterFallback();
    }

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
