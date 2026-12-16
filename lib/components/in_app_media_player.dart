import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../core/app_theme.dart';

class InAppMediaPlayerPage extends StatefulWidget {
  final File file;
  final String title;
  final bool isAudio;
  final VoidCallback onSendSingle;

  const InAppMediaPlayerPage({
    super.key,
    required this.file,
    required this.title,
    required this.isAudio,
    required this.onSendSingle,
  });

  @override
  State<InAppMediaPlayerPage> createState() => _InAppMediaPlayerPageState();
}

class _InAppMediaPlayerPageState extends State<InAppMediaPlayerPage> {
  late final VideoPlayerController _controller;
  bool _isReady = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      _controller = VideoPlayerController.file(widget.file);
      await _controller.initialize();
      await _controller.setLooping(false);
      _controller.addListener(_onPlayerTick);
      await _controller.play();
      if (mounted) {
        setState(() => _isReady = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'Unable to play media: $e');
      }
    }
  }

  void _onPlayerTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (_isReady || _errorMsg == null) {
      _controller.removeListener(_onPlayerTick);
      _controller.dispose();
    }
    super.dispose();
  }

  String _fmt(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final duration = _isReady ? _controller.value.duration : Duration.zero;
    final position = _isReady ? _controller.value.position : Duration.zero;
    final maxMs = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
    final curMs = position.inMilliseconds.clamp(0, duration.inMilliseconds).toDouble();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        titleSpacing: 0,
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, color: Colors.white),
        ),
        actions: [
          TextButton.icon(
            onPressed: widget.onSendSingle,
            icon: const Icon(Icons.send_rounded,
                size: 18, color: Color(0xFF60A5FA)),
            label: const Text(
              'Send',
              style: TextStyle(
                color: Color(0xFF60A5FA),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _errorMsg != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _errorMsg!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              )
            : !_isReady
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.brandBlue),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: widget.isAudio
                              ? Container(
                                  width: 210,
                                  height: 210,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0x33F59E0B),
                                        Color(0x1A0D6EFD),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    border: Border.all(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.55),
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _controller.value.isPlaying
                                            ? Icons.graphic_eq_rounded
                                            : Icons.music_note_rounded,
                                        size: 68,
                                        color: const Color(0xFFF59E0B),
                                      ),
                                      const SizedBox(height: 10),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 18),
                                        child: Text(
                                          widget.title,
                                          maxLines: 2,
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : AspectRatio(
                                  aspectRatio: _controller.value.aspectRatio > 0
                                      ? _controller.value.aspectRatio
                                      : 16 / 9,
                                  child: VideoPlayer(_controller),
                                ),
                        ),
                      ),

                      // Playback Controls + Seekbar
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        decoration: const BoxDecoration(
                          color: AppTheme.surfaceDark,
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(22)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: AppTheme.brandBlue,
                                inactiveTrackColor: AppTheme.surfaceElevated,
                                thumbColor: const Color(0xFF38BDF8),
                                trackHeight: 3.5,
                              ),
                              child: Slider(
                                value: curMs,
                                min: 0,
                                max: maxMs,
                                onChanged: (val) {
                                  _controller.seekTo(
                                    Duration(milliseconds: val.round()),
                                  );
                                },
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _fmt(position),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    _fmt(duration),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    final target = position -
                                        const Duration(seconds: 10);
                                    _controller.seekTo(target < Duration.zero
                                        ? Duration.zero
                                        : target);
                                  },
                                  icon: const Icon(Icons.replay_10_rounded,
                                      color: Colors.white, size: 28),
                                ),
                                const SizedBox(width: 22),
                                GestureDetector(
                                  onTap: () {
                                    if (_controller.value.isPlaying) {
                                      _controller.pause();
                                    } else {
                                      _controller.play();
                                    }
                                    setState(() {});
                                  },
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppTheme.brandBlue,
                                    ),
                                    child: Icon(
                                      _controller.value.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 22),
                                IconButton(
                                  onPressed: () {
                                    final target = position +
                                        const Duration(seconds: 10);
                                    _controller.seekTo(target > duration
                                        ? duration
                                        : target);
                                  },
                                  icon: const Icon(Icons.forward_10_rounded,
                                      color: Colors.white, size: 28),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}