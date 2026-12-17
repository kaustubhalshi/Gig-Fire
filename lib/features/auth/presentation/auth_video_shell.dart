import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

enum AuthVideoScene {
  login('assets/auth/reset_loop.mp4', 'assets/auth/reset_poster.jpg'),
  registration(
    'assets/auth/register_loop.mp4',
    'assets/auth/register_poster.jpg',
  ),
  passwordReset('assets/auth/auth_loop.mp4', 'assets/auth/auth_poster.jpg');

  const AuthVideoScene(this.clip, this.poster);

  final String clip;
  final String poster;
}

class AuthVideoShell extends StatelessWidget {
  const AuthVideoShell({required this.scene, required this.child, super.key});

  final AuthVideoScene scene;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF111C18),
        body: Stack(
          fit: StackFit.expand,
          children: [
            _AuthVideoBackground(key: ValueKey(scene), scene: scene),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.45, 1.0],
                  colors: [
                    Color(0x5210251D),
                    Color(0x2610251D),
                    Color(0xE010251D),
                  ],
                ),
              ),
            ),
            SafeArea(child: child),
          ],
        ),
      ),
    );
  }
}

class _AuthVideoBackground extends StatefulWidget {
  const _AuthVideoBackground({required this.scene, super.key});

  final AuthVideoScene scene;

  @override
  State<_AuthVideoBackground> createState() => _AuthVideoBackgroundState();
}

class _AuthVideoBackgroundState extends State<_AuthVideoBackground> {
  VideoPlayerController? _player;
  late final AppLifecycleListener _lifecycle;
  bool _reduceMotion = true;
  bool _isCurrent = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (_) => unawaited(_syncPlayback()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (!_reduceMotion && _isCurrent && _player == null) {
      final player = VideoPlayerController.asset(
        widget.scene.clip,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _player = player;
      player.addListener(_handlePlayerError);
      unawaited(_initialize(player));
    } else {
      unawaited(_syncPlayback());
    }
  }

  Future<void> _initialize(VideoPlayerController player) async {
    try {
      await player.initialize();
      if (!mounted) return;
      await player.setVolume(0);
      await player.setLooping(true);
      if (!mounted) return;
      setState(() => _ready = true);
      await _syncPlayback();
    } on Exception {
      _usePoster();
    }
  }

  Future<void> _syncPlayback() async {
    final player = _player;
    if (!mounted || !_ready || player == null) return;

    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final shouldPlay =
        !_reduceMotion &&
        _isCurrent &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    try {
      if (shouldPlay) {
        await player.play();
      } else {
        await player.pause();
      }
    } on Exception {
      _usePoster();
    }
  }

  void _handlePlayerError() {
    if (_player?.value.hasError == true) _usePoster();
  }

  void _usePoster() {
    if (mounted && _ready) setState(() => _ready = false);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    final player = _player;
    if (player != null) {
      player.removeListener(_handlePlayerError);
      unawaited(player.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(widget.scene.poster, fit: BoxFit.cover),
            if (_ready && !_reduceMotion && player != null)
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: player.value.size.width,
                    height: player.value.size.height,
                    child: VideoPlayer(player),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
