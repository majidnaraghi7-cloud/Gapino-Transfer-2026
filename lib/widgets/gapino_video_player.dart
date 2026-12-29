import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class GapinoVideoPlayer extends StatefulWidget {
  const GapinoVideoPlayer({super.key, required this.url, this.height = 220});
  final String url;
  final double height;

  @override
  State<GapinoVideoPlayer> createState() => _GapinoVideoPlayerState();
}

class _GapinoVideoPlayerState extends State<GapinoVideoPlayer> {
  late VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {
        if (mounted) setState(() => _failed = true);
      });
  }

  @override
  void didUpdateWidget(covariant GapinoVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller.dispose();
      _failed = false;
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..initialize().then((_) {
          if (mounted) setState(() {});
        }).catchError((_) {
          if (mounted) setState(() => _failed = true);
        });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const Text('پخش ویدئو ممکن نیست.');
    if (!_controller.value.isInitialized) {
      return const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: VideoPlayer(_controller),
          ),
          IconButton.filledTonal(
            onPressed: () {
              setState(() {
                _controller.value.isPlaying ? _controller.pause() : _controller.play();
              });
            },
            icon: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
          Positioned(
            left: 8, right: 8, bottom: 8,
            child: VideoProgressIndicator(_controller, allowScrubbing: true),
          ),
        ],
      ),
    );
  }
}
