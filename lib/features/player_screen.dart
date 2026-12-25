import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../core/player_logic.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../services/subtitle_parser.dart';
import '../shared/widgets.dart';
import '../state/app_state.dart';

enum AspectMode { fit, fill, stretch, ratio169, ratio43 }
enum RepeatMode { off, one, all }

/// All orientations, so the rest of the app always rotates freely.
const allOrientations = [
  DeviceOrientation.portraitUp,
  DeviceOrientation.portraitDown,
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

Future<void> openPlayer(BuildContext context, List<VideoItem> queue, int index) async {
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PlayerScreen(queue: queue, index: index),
    fullscreenDialog: true,
  ));
  // Belt and braces: whatever the player constrained (orientation / system
  // UI), always free the rest of the app when returning from it.
  await SystemChrome.setPreferredOrientations(allOrientations);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

class PlayerScreen extends StatefulWidget {
  final List<VideoItem> queue;
  final int index;
  const PlayerScreen({super.key, required this.queue, required this.index});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  VideoPlayerController? _ctrl;
  late int _index;
  bool _controlsVisible = true;
  bool _locked = false;
  bool _loading = true;
  String? _error;
  Timer? _hideTimer;
  Timer? _progressTimer;
  AspectMode _aspect = AspectMode.fit;
  RepeatMode _repeat = RepeatMode.off;
  double _speed = 1.0;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  // gestures
  String? _gestureLabel;
  IconData? _gestureIcon;
  double? _gestureValue;
  double _brightness = 0.5, _volume = 0.5;
  Duration? _seekPreview;
  // subtitles
  List<SubtitleCue> _cues = [];
  bool _subsOn = true;
  String? _subName;
  bool _isLandscape = false;
  bool _inPip = false;
  double _doubleTapX = 0;
  Offset _tapDownPos = Offset.zero;
  Offset _scaleStart = Offset.zero;
  Offset _scaleAccum = Offset.zero;
  String? _scaleMode;
  // press-and-hold speed boost
  bool _holdSpeedActive = false;
  double _holdSpeed = 2.0;
  Offset _longPressStart = Offset.zero;
  // center-tap play/pause flash
  IconData? _centerFlashIcon;
  Timer? _centerFlashTimer;
  // keep screen on while playing
  bool _keepScreenOnApplied = false;
  // gentle swipe seek (accumulated from drag start)
  int _seekStartPosMs = 0;
  double _seekAccumDx = 0;
  DateTime? _seekDragStart;

  VideoItem get video => widget.queue[_index];
  AppState get state => context.read<AppState>();

  @override
  void initState() {
    super.initState();
    _index = widget.index;
    WidgetsBinding.instance.addObserver(this);
    _speed = state.settings.defaultSpeed;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (state.settings.autoRotate) {
      _isLandscape = true;
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    } else {
      final view = View.of(context);
      _isLandscape = view.physicalSize.width > view.physicalSize.height;
    }
    _initBrightnessVolume();
    _load(_index, autoplay: true);
  }

  Future<void> _initBrightnessVolume() async {
    try {
      _brightness = await state.media.getBrightness();
      _volume = await state.media.getVolume();
    } catch (_) {}
  }

  VideoPlayerController _makeController(VideoItem v) {
    if (v.isStream || v.uri.startsWith('http')) {
      return VideoPlayerController.networkUrl(Uri.parse(v.uri),
          httpHeaders: v.headers ?? const {});
    }
    if (v.path != null && v.path!.isNotEmpty && File(v.path!).existsSync()) {
      return VideoPlayerController.file(File(v.path!));
    }
    return VideoPlayerController.networkUrl(Uri.parse(v.uri));
  }

  Future<void> _load(int index, {bool autoplay = true}) async {
    _index = index;
    _loading = true;
    _error = null;
    _cues = [];
    _subName = null;
    _zoom = 1.0;
    _holdSpeedActive = false;
    _syncKeepScreenOn(false);
    if (mounted) setState(() {});
    final old = _ctrl;
    _ctrl = null;
    await old?.dispose();
    final ctrl = _makeController(video);
    _ctrl = ctrl;
    ctrl.addListener(_onTick);
    try {
      await ctrl.initialize();
      await ctrl.setPlaybackSpeed(_speed);
      await ctrl.setLooping(_repeat == RepeatMode.one);
      final resume = state.resumePosition(video);
      if (resume > 0 && resume < ctrl.value.duration.inMilliseconds - 3000) {
        await ctrl.seekTo(Duration(milliseconds: resume));
      }
      if (autoplay) await ctrl.play();
      await state.recordPlay(video);
      _loading = false;
      _scheduleHide();
      _loadSidecar();
    } catch (e) {
      _loading = false;
      _error = e.toString();
    }
    if (mounted) setState(() {});
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(seconds: 4), (_) => _saveProgress());
  }

  Future<void> _loadSidecar() async {
    if (video.path == null) return;
    try {
      final side = await state.media.sidecarSubtitle(video.path!);
      if (side != null && mounted) {
        final cues = SubtitleParser.parse(side['content']!);
        if (cues.isNotEmpty) {
          setState(() { _cues = cues; _subName = side['name']; _subsOn = true; });
        }
      }
    } catch (_) {}
  }

  void _onTick() {
    final c = _ctrl;
    if (c == null || !mounted) return;
    final v = c.value;
    if (v.hasError && _error == null) {
      setState(() => _error = v.errorDescription ?? 'error');
    }
    if (v.isInitialized && v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 400) &&
        !v.isPlaying) {
      _onCompleted();
    }
    _syncKeepScreenOn(v.isPlaying && _error == null);
    setState(() {});
  }

  bool _completing = false;
  Future<void> _onCompleted() async {
    if (_completing || _repeat == RepeatMode.one) return;
    _completing = true;
    await _saveProgress(finished: true);
    if (_index < widget.queue.length - 1) {
      await _load(_index + 1);
    } else if (_repeat == RepeatMode.all && widget.queue.isNotEmpty) {
      await _load(0);
    }
    _completing = false;
  }

  Future<void> _saveProgress({bool finished = false}) async {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    await state.recordProgress(video,
        finished ? c.value.duration.inMilliseconds : c.value.position.inMilliseconds,
        c.value.duration.inMilliseconds);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.inactive) {
      _inPip = await state.media.isInPip().catchError((_) => false);
      if (!_inPip) {
        _ctrl?.pause();
        _endHoldSpeed();
        _syncKeepScreenOn(false);
      }
      _saveProgress();
      if (mounted) setState(() {});
    } else if (s == AppLifecycleState.resumed) {
      _inPip = false;
      _syncKeepScreenOn(_ctrl?.value.isPlaying ?? false);
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _progressTimer?.cancel();
    _centerFlashTimer?.cancel();
    _saveProgress();
    _ctrl?.removeListener(_onTick);
    _ctrl?.dispose();
    state.media.setBrightness(-1).catchError((_) {});
    state.media.setKeepScreenOn(false).catchError((_) {});
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(allOrientations);
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_ctrl?.value.isPlaying ?? false)) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  /// Screen stays on only while a video is actually playing.
  void _syncKeepScreenOn(bool playing) {
    if (_keepScreenOnApplied == playing) return;
    _keepScreenOnApplied = playing;
    state.media.setKeepScreenOn(playing).catchError((_) {});
  }

  void _togglePlayPause({bool flash = false}) {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
      _saveProgress();
      _hideTimer?.cancel();
      setState(() => _controlsVisible = true);
      if (flash) _flashCenter(Icons.pause_rounded);
    } else {
      c.play();
      _scheduleHide();
      if (flash) _flashCenter(Icons.play_arrow_rounded);
    }
    setState(() {});
  }

  void _flashCenter(IconData icon) {
    _centerFlashTimer?.cancel();
    setState(() => _centerFlashIcon = icon);
    _centerFlashTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => _centerFlashIcon = null);
    });
  }

  // Press-and-hold: temporarily speed up, restore exact speed on release.
  void _onLongPressStart(LongPressStartDetails d) {
    final c = _ctrl;
    if (_locked || c == null || !c.value.isInitialized || !c.value.isPlaying) {
      return;
    }
    _longPressStart = d.globalPosition;
    _holdSpeed = holdSpeedFor(_speed);
    _holdSpeedActive = true;
    c.setPlaybackSpeed(_holdSpeed);
    setState(() {});
  }

  void _onLongPressMove(LongPressMoveUpdateDetails d) {
    // If the finger drifts into a swipe, cancel the boost.
    if (_holdSpeedActive &&
        (d.globalPosition - _longPressStart).distance > 70) {
      _endHoldSpeed();
    }
  }

  void _endHoldSpeed() {
    if (!_holdSpeedActive) return;
    _holdSpeedActive = false;
    _ctrl?.setPlaybackSpeed(_speed);
    if (mounted) setState(() {});
  }

  void _seekBy(int seconds) {
    final c = _ctrl;
    if (c == null) return;
    final target = c.value.position + Duration(seconds: seconds);
    c.seekTo(target < Duration.zero ? Duration.zero
        : (target > c.value.duration ? c.value.duration : target));
    _showGesture(seconds >= 0 ? Icons.forward_10 : Icons.replay_10,
        '${seconds >= 0 ? '+' : ''}${seconds}s', null);
    _scheduleHide();
  }

  void _showGesture(IconData icon, String label, double? value) {
    setState(() { _gestureIcon = icon; _gestureLabel = label; _gestureValue = value; });
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && _gestureLabel == label) {
        setState(() { _gestureLabel = null; _gestureValue = null; });
      }
    });
  }

  void _onVerticalDrag(DragUpdateDetails d, bool leftSide) {
    if (!state.settings.gestures || _locked) return;
    final delta = -d.delta.dy / 220;
    if (leftSide) {
      _brightness = (_brightness + delta).clamp(0.0, 1.0);
      state.media.setBrightness(_brightness).catchError((_) {});
      _showGesture(Icons.brightness_6, '${(_brightness * 100).round()}%', _brightness);
    } else {
      _volume = (_volume + delta).clamp(0.0, 1.0);
      state.media.setVolume(_volume).catchError((_) {});
      _showGesture(_volume == 0 ? Icons.volume_off : Icons.volume_up,
          '${(_volume * 100).round()}%', _volume);
    }
  }

  /// Gentle swipe seek: distance from drag start maps to a few seconds for
  /// small movements, capped per full-screen-width swipe (see
  /// [swipeSeekDeltaMs]), instead of jumping a fraction of the whole video.
  void _onHorizontalDragDelta(double deltaDx) {
    final c = _ctrl;
    if (!state.settings.gestures || _locked || c == null ||
        !c.value.isInitialized) {
      return;
    }
    final width = MediaQuery.of(context).size.width;
    final total = c.value.duration.inMilliseconds;
    _seekAccumDx += deltaDx;
    final elapsedSec = _seekDragStart == null
        ? 1.0
        : DateTime.now().difference(_seekDragStart!).inMilliseconds / 1000.0;
    final dxFraction = _seekAccumDx / width;
    final deltaMs = swipeSeekDeltaMs(
      dxFraction: dxFraction,
      durationMs: total,
      velocityFractionPerSec:
          elapsedSec > 0.05 ? dxFraction / elapsedSec : 0,
    );
    final next = (_seekStartPosMs + deltaMs).clamp(0, total).toInt();
    setState(() => _seekPreview = Duration(milliseconds: next));
    final deltaSec = deltaMs / 1000.0;
    final sign = deltaSec >= 0 ? '+' : '−';
    _showGesture(
        deltaSec >= 0 ? Icons.fast_forward : Icons.fast_rewind,
        '$sign${deltaSec.abs().toStringAsFixed(deltaSec.abs() < 10 ? 1 : 0)}s'
        '  •  ${fmtDuration(_seekPreview!)} / ${fmtDuration(c.value.duration)}',
        null);
  }

  void _onHorizontalDragEnd() {
    if (_seekPreview != null) {
      _ctrl?.seekTo(_seekPreview!);
      setState(() => _seekPreview = null);
    }
    _seekAccumDx = 0;
    _seekDragStart = null;
  }

  Future<void> _pickSubtitle() async {
    final s = state.s;
    try {
      final picked = await state.media.pickFile(
          ['application/x-subrip', 'text/vtt', 'text/plain', '*/*']);
      if (picked == null) return;
      final content = await state.media.readText(picked['uri']!);
      if (content == null) throw Exception('empty');
      final cues = SubtitleParser.parse(content);
      if (cues.isEmpty) throw Exception('no cues');
      setState(() { _cues = cues; _subName = picked['name']; _subsOn = true; });
      if (mounted) snack(context, s.subtitleLoaded);
    } catch (_) {
      if (mounted) snack(context, s.subtitleFailed);
    }
  }

  void _toggleRotate() {
    setState(() => _isLandscape = !_isLandscape);
    // Constrain only while inside the player; dispose()/openPlayer always
    // restore all orientations for the rest of the app.
    SystemChrome.setPreferredOrientations(_isLandscape
        ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
        : [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  }

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final c = _ctrl;
    final showUi = _controlsVisible && !_inPip;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: _buildVideo(c)),
        // gesture layer (single scale recognizer: 1 finger = swipe, 2 = pinch)
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapDown: (d) => _tapDownPos = d.globalPosition,
            onTap: () {
              final size = MediaQuery.of(context).size;
              final inCenter = !_locked &&
                  _tapDownPos.dx > size.width * 0.35 &&
                  _tapDownPos.dx < size.width * 0.65 &&
                  _tapDownPos.dy > size.height * 0.30 &&
                  _tapDownPos.dy < size.height * 0.70;
              if (inCenter) {
                _togglePlayPause(flash: true);
              } else {
                _toggleControls();
              }
            },
            onDoubleTapDown: (d) => _doubleTapX = d.globalPosition.dx,
            onDoubleTap: _locked ? null : () {
              final width = MediaQuery.of(context).size.width;
              if (_doubleTapX < width / 3) {
                _seekBy(-state.settings.doubleTapSeconds);
              } else if (_doubleTapX > width * 2 / 3) {
                _seekBy(state.settings.doubleTapSeconds);
              } else {
                _togglePlayPause(flash: true);
              }
            },
            onLongPressStart: _onLongPressStart,
            onLongPressMoveUpdate: _onLongPressMove,
            onLongPressEnd: (_) => _endHoldSpeed(),
            onLongPressCancel: _endHoldSpeed,
            onScaleStart: (d) {
              _scaleStart = d.focalPoint;
              _scaleAccum = Offset.zero;
              _scaleMode = null;
              _baseZoom = _zoom;
            },
            onScaleUpdate: (d) {
              if (_locked || _holdSpeedActive) return;
              if (d.pointerCount >= 2) {
                setState(() => _zoom = (_baseZoom * d.scale).clamp(1.0, 3.5));
                return;
              }
              if (!state.settings.gestures) return;
              _scaleAccum += d.focalPointDelta;
              if (_scaleMode == null && _scaleAccum.distance > 14) {
                _scaleMode = _scaleAccum.dx.abs() > _scaleAccum.dy.abs()
                    ? 'seek' : 'vertical';
                if (_scaleMode == 'seek') {
                  _seekStartPosMs =
                      _ctrl?.value.position.inMilliseconds ?? 0;
                  _seekAccumDx = 0;
                  _seekDragStart = DateTime.now();
                }
              }
              if (_scaleMode == 'vertical') {
                final left = _scaleStart.dx <
                    MediaQuery.of(context).size.width / 2;
                _onVerticalDrag(
                    DragUpdateDetails(
                        globalPosition: d.focalPoint,
                        delta: Offset(0, d.focalPointDelta.dy)),
                    left);
              } else if (_scaleMode == 'seek') {
                _onHorizontalDragDelta(d.focalPointDelta.dx);
              }
            },
            onScaleEnd: (_) {
              _baseZoom = _zoom;
              if (_scaleMode == 'seek') {
                _onHorizontalDragEnd();
              }
              _scaleMode = null;
            },
          ),
        ),
        if (_subsOn && _cues.isNotEmpty && c != null && c.value.isInitialized)
          _buildSubtitle(c),
        if (_loading)
          const Center(child: CircularProgressIndicator(color: Colors.white)),
        if (_error != null) _buildError(s),
        if (_gestureLabel != null && !_holdSpeedActive)
          _buildGestureIndicator(),
        if (_centerFlashIcon != null)
          Center(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: Icon(_centerFlashIcon, color: Colors.white, size: 52),
            ),
          ),
        if (_holdSpeedActive)
          Positioned(
            top: 0, left: 0, right: 0,
            child: SafeArea(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.fast_forward_rounded,
                        color: Colors.white, size: 22),
                    const SizedBox(width: 6),
                    Text('${_holdSpeed % 1 == 0 ? _holdSpeed.toInt() : _holdSpeed}×',
                        style: const TextStyle(color: Colors.white,
                            fontWeight: FontWeight.w900, fontSize: 17)),
                  ]),
                ),
              ),
            ),
          ),
        if (showUi && !_locked) _buildTopBar(s),
        if (showUi && !_locked && _error == null) _buildBottomBar(s, c),
        if (_locked && showUi)
          PositionedDirectional(
            start: 16, bottom: 28,
            child: _roundBtn(Icons.lock, s.unlock,
                () => setState(() { _locked = false; _scheduleHide(); })),
          ),
      ]),
    );
  }

  Widget _buildVideo(VideoPlayerController? c) {
    if (c == null || !c.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    final size = c.value.size;
    double ratio = c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio;
    if (_aspect == AspectMode.ratio169) ratio = 16 / 9;
    if (_aspect == AspectMode.ratio43) ratio = 4 / 3;
    Widget player = VideoPlayer(c);
    Widget sized;
    switch (_aspect) {
      case AspectMode.fill:
        sized = FittedBox(fit: BoxFit.cover,
            child: SizedBox(width: size.width, height: size.height, child: player));
        break;
      case AspectMode.stretch:
        sized = SizedBox.expand(child: player);
        break;
      default:
        sized = Center(child: AspectRatio(aspectRatio: ratio, child: player));
    }
    return Transform.scale(scale: _zoom, child: sized);
  }

  Widget _buildSubtitle(VideoPlayerController c) {
    final settings = state.settings;
    final cue = SubtitleParser.cueAt(_cues, c.value.position,
        Duration(milliseconds: settings.subtitleOffsetMs));
    if (cue == null) return const SizedBox.shrink();
    final h = MediaQuery.of(context).size.height;
    return Positioned(
      left: 24, right: 24, bottom: h * settings.subtitlePosition,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: settings.subtitleBgOpacity),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(cue.text, textAlign: TextAlign.center,
              style: TextStyle(
                  color: Color(settings.subtitleColor),
                  fontSize: settings.subtitleSize,
                  fontWeight: FontWeight.w600,
                  shadows: const [Shadow(blurRadius: 4, color: Colors.black)])),
        ),
      ),
    );
  }

  Widget _buildError(dynamic s) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, color: Colors.white70, size: 56),
          const SizedBox(height: 14),
          Text(s.playbackError,
              style: const TextStyle(color: Colors.white, fontSize: 19,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(s.playbackErrorSub, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60)),
          const SizedBox(height: 18),
          Row(mainAxisSize: MainAxisSize.min, children: [
            FilledButton.icon(onPressed: () => _load(_index),
                icon: const Icon(Icons.refresh), label: Text(s.tryAgain)),
            const SizedBox(width: 12),
            OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                child: Text(s.cancel)),
          ]),
        ]),
      ),
    );
  }

  Widget _buildGestureIndicator() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(18)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(_gestureIcon, color: Colors.white, size: 34),
          const SizedBox(height: 6),
          Text(_gestureLabel ?? '',
              style: const TextStyle(color: Colors.white,
                  fontWeight: FontWeight.w700, fontSize: 16)),
          if (_gestureValue != null) ...[
            const SizedBox(height: 8),
            SizedBox(width: 130, child: LinearProgressIndicator(
                value: _gestureValue, color: Colors.white,
                backgroundColor: Colors.white24)),
          ],
        ]),
      ),
    );
  }

  Widget _roundBtn(IconData icon, String tooltip, VoidCallback? onTap,
      {double size = 24}) {
    return IconButton(
      tooltip: tooltip, onPressed: onTap,
      icon: Icon(icon, color: Colors.white, size: size),
      style: IconButton.styleFrom(
          backgroundColor: Colors.black.withValues(alpha: 0.35)),
    );
  }

  Widget _buildTopBar(dynamic s) {
    return Positioned(
      top: 0, left: 0, right: 0,
      child: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.black87, Colors.transparent])),
        child: SafeArea(
          bottom: false,
          child: Row(children: [
            IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context)),
            Expanded(child: Text(video.name, maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white,
                    fontWeight: FontWeight.w700, fontSize: 16))),
            _roundBtn(Icons.subtitles_outlined, s.subtitles, () => _subtitleSheet(s)),
            _roundBtn(Icons.audiotrack_outlined, s.audio, () => _audioSheet(s)),
            _roundBtn(Icons.picture_in_picture_alt_outlined, s.pip, () async {
              final sz = _ctrl?.value.size;
              final ok = await state.media.enterPip(
                  (sz?.width ?? 16).round(), (sz?.height ?? 9).round());
              if (!ok && mounted) snack(context, s.error);
            }),
            _roundBtn(Icons.screen_rotation_outlined, s.rotate, _toggleRotate),
            _roundBtn(Icons.lock_outline, s.lock,
                () => setState(() { _locked = true; _controlsVisible = true; })),
          ]),
        ),
      ),
    );
  }

  Widget _buildBottomBar(dynamic s, VideoPlayerController? c) {
    final v = c?.value;
    final pos = _seekPreview ?? v?.position ?? Duration.zero;
    final dur = v?.duration ?? Duration.zero;
    final buffered = (v != null && v.buffered.isNotEmpty)
        ? v.buffered.last.end : Duration.zero;
    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
            begin: Alignment.bottomCenter, end: Alignment.topCenter,
            colors: [Colors.black87, Colors.transparent])),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Progress always runs left -> right, even in Arabic RTL.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Text(fmtDuration(pos),
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
                Expanded(
                  child: Stack(alignment: Alignment.center, children: [
                    if (dur.inMilliseconds > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: LinearProgressIndicator(
                          value: (buffered.inMilliseconds / dur.inMilliseconds)
                              .clamp(0.0, 1.0),
                          color: Colors.white38,
                          backgroundColor: Colors.white12,
                          minHeight: 3,
                        ),
                      ),
                    Slider(
                      value: dur.inMilliseconds > 0
                          ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                          : 0,
                      onChanged: dur.inMilliseconds > 0
                          ? (val) => setState(() => _seekPreview = Duration(
                              milliseconds: (val * dur.inMilliseconds).round()))
                          : null,
                      onChangeEnd: (val) {
                        c?.seekTo(Duration(
                            milliseconds: (val * dur.inMilliseconds).round()));
                        setState(() => _seekPreview = null);
                        _scheduleHide();
                      },
                    ),
                  ]),
                ),
                Text(fmtDuration(dur),
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ]),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _roundBtn(Icons.aspect_ratio, s.aspectRatio, () => _aspectSheet(s)),
              const SizedBox(width: 6),
              _roundBtn(
                  _repeat == RepeatMode.one ? Icons.repeat_one : Icons.repeat,
                  _repeat == RepeatMode.off ? s.repeatOff
                      : _repeat == RepeatMode.one ? s.repeatOne : s.repeatAll,
                  () {
                    setState(() => _repeat =
                        RepeatMode.values[(_repeat.index + 1) % 3]);
                    _ctrl?.setLooping(_repeat == RepeatMode.one);
                    snack(context, _repeat == RepeatMode.off ? s.repeatOff
                        : _repeat == RepeatMode.one ? s.repeatOne : s.repeatAll);
                  }),
              const SizedBox(width: 6),
              _roundBtn(Icons.skip_previous_rounded, s.previousVideo,
                  _index > 0 ? () => _load(_index - 1) : null, size: 30),
              _roundBtn(Icons.replay_10, '-10s', () => _seekBy(-10), size: 30),
              const SizedBox(width: 8),
              IconButton(
                tooltip: (v?.isPlaying ?? false) ? s.pause : s.play,
                onPressed: () => _togglePlayPause(),
                icon: Icon((v?.isPlaying ?? false)
                    ? Icons.pause_circle_filled : Icons.play_circle_filled,
                color: Colors.white, size: 62),
              ),
              const SizedBox(width: 8),
              _roundBtn(Icons.forward_10, '+10s', () => _seekBy(10), size: 30),
              _roundBtn(Icons.skip_next_rounded, s.nextVideo,
                  _index < widget.queue.length - 1
                      ? () => _load(_index + 1) : null, size: 30),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => _speedSheet(s),
                child: Text('${_speed}x',
                    style: const TextStyle(color: Colors.white,
                        fontWeight: FontWeight.w800)),
              ),
              _roundBtn(Icons.fullscreen, s.fullscreen, _toggleRotate),
            ]),
            const SizedBox(height: 6),
          ]),
        ),
      ),
    );
  }

  void _speedSheet(dynamic s) {
    showModalBottomSheet(context: context, builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(s.speed,
            style: const TextStyle(fontWeight: FontWeight.w800))),
        Wrap(spacing: 8, children: [
          for (final sp in [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
            ChoiceChip(
              label: Text('${sp}x'), selected: _speed == sp,
              onSelected: (_) {
                setState(() => _speed = sp);
                _ctrl?.setPlaybackSpeed(sp);
                Navigator.pop(ctx);
              },
            ),
        ]),
        const SizedBox(height: 16),
      ]),
    ));
  }

  void _aspectSheet(dynamic s) {
    final options = <(AspectMode, String)>[
      (AspectMode.fit, s.fit), (AspectMode.fill, s.fill),
      (AspectMode.stretch, s.stretch),
      (AspectMode.ratio169, '16:9'), (AspectMode.ratio43, '4:3'),
    ];
    showModalBottomSheet(context: context, builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(s.aspectRatio,
            style: const TextStyle(fontWeight: FontWeight.w800))),
        for (final (mode, label) in options)
          ListTile(
            title: Text(label),
            trailing: _aspect == mode ? const Icon(Icons.check) : null,
            onTap: () { setState(() => _aspect = mode); Navigator.pop(ctx); },
          ),
      ]),
    ));
  }

  void _audioSheet(dynamic s) {
    showModalBottomSheet(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setLocal) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.audio, style: Theme.of(ctx).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.volume_up),
              Expanded(child: Slider(
                value: _volume,
                onChanged: (v) {
                  setLocal(() => _volume = v);
                  state.media.setVolume(v).catchError((_) {});
                },
              )),
              Text('${(_volume * 100).round()}%'),
            ]),
            const SizedBox(height: 8),
            Text(s.tracksUnsupported,
                style: TextStyle(color: Theme.of(ctx).hintColor)),
          ]),
        ),
      )));
  }

  void _subtitleSheet(dynamic s) {
    final settings = state.settings;
    showModalBottomSheet(context: context, isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.subtitles, style: Theme.of(ctx).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(_subName ?? s.noSubtitle,
                  style: TextStyle(color: Theme.of(ctx).hintColor)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.subtitles),
                value: _subsOn && _cues.isNotEmpty,
                onChanged: _cues.isEmpty ? null
                    : (v) { setLocal(() {}); setState(() => _subsOn = v); },
              ),
              FilledButton.icon(
                onPressed: () { Navigator.pop(ctx); _pickSubtitle(); },
                icon: const Icon(Icons.file_open_outlined),
                label: Text(s.loadSubtitle),
              ),
              const SizedBox(height: 16),
              Text('${s.subtitleSync}: ${settings.subtitleOffsetMs} ms'),
              Row(children: [
                IconButton(icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () { setLocal(() =>
                        settings.subtitleOffsetMs -= 250); state.saveSettings(); }),
                Expanded(child: Slider(
                  value: settings.subtitleOffsetMs.toDouble(),
                  min: -10000, max: 10000, divisions: 80,
                  onChanged: (v) { setLocal(() =>
                      settings.subtitleOffsetMs = v.round()); },
                  onChangeEnd: (_) => state.saveSettings(),
                )),
                IconButton(icon: const Icon(Icons.add_circle_outline),
                    onPressed: () { setLocal(() =>
                        settings.subtitleOffsetMs += 250); state.saveSettings(); }),
              ]),
              Text('${s.subtitleSize}: ${settings.subtitleSize.round()}'),
              Slider(value: settings.subtitleSize, min: 12, max: 34,
                  onChanged: (v) => setLocal(() => settings.subtitleSize = v),
                  onChangeEnd: (_) => state.saveSettings()),
              Text(s.subtitleColor),
              const SizedBox(height: 8),
              Wrap(spacing: 10, children: [
                for (final col in [0xFFFFFFFF, 0xFFFFFF00, 0xFF00E5FF,
                    0xFF69F0AE, 0xFFFF80AB, 0xFFFFAB40])
                  GestureDetector(
                    onTap: () { setLocal(() =>
                        settings.subtitleColor = col); state.saveSettings(); },
                    child: Container(width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: Color(col), shape: BoxShape.circle,
                        border: Border.all(
                            color: settings.subtitleColor == col
                                ? Theme.of(ctx).colorScheme.primary
                                : Colors.grey, width: 3),
                      )),
                  ),
              ]),
              const SizedBox(height: 12),
              Text('${s.subtitleBg}: ${(settings.subtitleBgOpacity * 100).round()}%'),
              Slider(value: settings.subtitleBgOpacity, min: 0, max: 0.95,
                  onChanged: (v) => setLocal(() =>
                      settings.subtitleBgOpacity = v),
                  onChangeEnd: (_) => state.saveSettings()),
              Text('${s.subtitlePos}: ${(settings.subtitlePosition * 100).round()}%'),
              Slider(value: settings.subtitlePosition, min: 0.02, max: 0.45,
                  onChanged: (v) => setLocal(() =>
                      settings.subtitlePosition = v),
                  onChangeEnd: (_) => state.saveSettings()),
              const SizedBox(height: 6),
              Text(s.tracksUnsupported,
                  style: TextStyle(color: Theme.of(ctx).hintColor, fontSize: 12.5)),
            ]),
          ),
        )));
  }
}
