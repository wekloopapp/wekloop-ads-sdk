import 'package:flutter/material.dart';
import 'package:wekloop_ads_video/wekloop_ads_video.dart';

void main() {
  runApp(const VideoExampleApp());
}

class VideoExampleApp extends StatelessWidget {
  const VideoExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('WekLoop Native Video Demo')),
        body: Center(
          child: SizedBox(
            height: 240,
            width: double.infinity,
            child: WekLoopNativeVideoPlayer.builder(
              context,
              'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              null,
              true,
            ),
          ),
        ),
      ),
    );
  }
}
