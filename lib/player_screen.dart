// المشغّل: بيشغّل الريلز واحد ورا التاني (تشغيل تلقائي للي بعده)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'models.dart';
import 'theme.dart';

class PlayerScreen extends StatefulWidget {
  final List<QueueEntry> entries;
  const PlayerScreen({super.key, required this.entries});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  int i = 0;
  VideoPlayerController? vc;
  bool loading = true;
  String? err;
  bool auto = true;
  bool ui = true;
  bool _advancing = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open(0));
  }

  @override
  void dispose() {
    _gen++;
    vc?.removeListener(_tick);
    vc?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _open(int idx) async {
    final gen = ++_gen;
    final old = vc;
    old?.removeListener(_tick);
    setState(() {
      i = idx;
      vc = null;
      loading = true;
      err = null;
      _advancing = false;
    });
    // نستنى الإطار يتبني من غير المشغّل القديم قبل ما نقفله
    await WidgetsBinding.instance.endOfFrame;
    await old?.dispose();
    if (!mounted || gen != _gen) return;

    final ctl = VideoPlayerController.networkUrl(
        Uri.parse(widget.entries[idx].item.video!));
    try {
      await ctl.initialize();
    } catch (_) {
      await ctl.dispose();
      if (!mounted || gen != _gen) return;
      setState(() {
        loading = false;
        err = 'تعذر تشغيل الفيديو (ممكن الرابط انتهى — اعمل جلب تاني)';
      });
      if (auto) _skipLater(gen);
      return;
    }
    if (!mounted || gen != _gen) {
      await ctl.dispose();
      return;
    }
    ctl.addListener(_tick);
    await ctl.setLooping(false);
    await ctl.play();
    setState(() {
      vc = ctl;
      loading = false;
    });
  }

  void _skipLater(int gen) {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && gen == _gen) _next();
    });
  }

  void _tick() {
    final v = vc?.value;
    if (v == null || !v.isInitialized || _advancing) return;
    final done = v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 200) &&
        !v.isPlaying;
    if (done && auto) {
      _advancing = true;
      _next();
    }
  }

  void _next() {
    if (i + 1 < widget.entries.length) {
      _open(i + 1);
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _prev() {
    if (i > 0) {
      _open(i - 1);
    } else {
      vc?.seekTo(Duration.zero);
    }
  }

  Widget _video() {
    if (loading) return const CircularProgressIndicator();
    if (err != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(err!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kBad)),
          const SizedBox(height: 8),
          TextButton(onPressed: _next, child: const Text('التالي')),
        ]),
      );
    }
    final v = vc;
    if (v == null) return const SizedBox.shrink();
    return AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v));
  }

  Widget _overlay(QueueEntry e) {
    final v = vc;
    return Positioned.fill(
      child: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black87, Colors.transparent],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(children: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text(
                          '${i + 1} / ${widget.entries.length}  •  ${fmtDate(e.item.ts)}',
                          style: const TextStyle(color: kMute, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'افتح في فيسبوك',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: () => launchUrl(Uri.parse(e.item.link),
                      mode: LaunchMode.externalApplication),
                ),
              ]),
            ),
          ),
          const Spacer(),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black87, Colors.transparent],
              ),
            ),
            child: SafeArea(
              top: false,
              child: v == null
                  ? const SizedBox(height: 56)
                  : ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: v,
                      builder: (_, val, __) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VideoProgressIndicator(
                            v,
                            allowScrubbing: true,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            colors: const VideoProgressColors(
                                playedColor: kAccent),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                iconSize: 32,
                                icon: const Icon(Icons.skip_previous),
                                onPressed: _prev,
                              ),
                              IconButton(
                                iconSize: 48,
                                icon: Icon(val.isPlaying
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_filled),
                                onPressed: () =>
                                    val.isPlaying ? v.pause() : v.play(),
                              ),
                              IconButton(
                                iconSize: 32,
                                icon: const Icon(Icons.skip_next),
                                onPressed: _next,
                              ),
                              IconButton(
                                tooltip: 'تشغيل تلقائي للي بعده',
                                icon: Icon(Icons.playlist_play,
                                    color: auto ? kAccent : kMute),
                                onPressed: () => setState(() => auto = !auto),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entries[i];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => ui = !ui),
        onVerticalDragEnd: (d) {
          final vy = d.primaryVelocity ?? 0;
          if (vy < -300) {
            _next();
          } else if (vy > 300) {
            _prev();
          }
        },
        child: Stack(
          children: [
            Positioned.fill(child: Center(child: _video())),
            if (ui) _overlay(e),
          ],
        ),
      ),
    );
  }
}
