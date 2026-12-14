import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

/// Mechanical tactical reticle brackets that pulse crisply when playing.
/// Isolated in a [RepaintBoundary] and pauses automatically on pause,
/// background, or `MediaQuery.disableAnimationsOf(context)`.
class R6MechanicalReticle extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final Widget child;

  const R6MechanicalReticle({
    super.key,
    required this.isPlaying,
    required this.color,
    required this.child,
  });

  @override
  State<R6MechanicalReticle> createState() => _R6MechanicalReticleState();
}

class _R6MechanicalReticleState extends State<R6MechanicalReticle>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant R6MechanicalReticle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tickerEnabled = TickerMode.of(context);
    final shouldRun = widget.isPlaying && _inForeground && tickerEnabled && !reduceMotion;
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsets.all(7),
          child: widget.child,
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => CustomPaint(
                  painter: _R6ReticlePainter(
                    color: widget.color,
                    inset: _ctrl.value * 3.0,
                    active: widget.isPlaying,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _R6ReticlePainter extends CustomPainter {
  final Color color;
  final double inset;
  final bool active;

  const _R6ReticlePainter({
    required this.color,
    required this.inset,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke;
    const len = 18.0;
    final i = inset;
    final w = size.width;
    final h = size.height;

    // 4 mechanical corner brackets
    canvas.drawPath(Path()..moveTo(i, i + len)..lineTo(i, i)..lineTo(i + len, i), p);
    canvas.drawPath(Path()..moveTo(w - i - len, i)..lineTo(w - i, i)..lineTo(w - i, i + len), p);
    canvas.drawPath(Path()..moveTo(i, h - i - len)..lineTo(i, h - i)..lineTo(i + len, h - i), p);
    canvas.drawPath(Path()..moveTo(w - i - len, h - i)..lineTo(w - i, h - i)..lineTo(w - i, h - i - len), p);

    // Subtle mid-edge tick marks
    final tickPaint = Paint()
      ..color = color.withValues(alpha: active ? 0.65 : 0.30)
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(w / 2 - 8, 2), Offset(w / 2 + 8, 2), tickPaint);
    canvas.drawLine(Offset(w / 2 - 8, h - 2), Offset(w / 2 + 8, h - 2), tickPaint);
  }

  @override
  bool shouldRepaint(covariant _R6ReticlePainter oldDelegate) =>
      oldDelegate.inset != inset ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}

/// Exclusive Rainbow Six (Zofia / Team Rainbow) tactical drone-cam Home Hero.
class R6TacticalHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const R6TacticalHomeHero({
    super.key,
    required this.tokens,
    required this.audio,
    required this.onPlayToggle,
    required this.onShuffle,
  });

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    final imgs = t.galleryAssets;
    final track = audio.currentTrack;

    return ThemedShapeContainer(
      tokens: t,
      cut: 12,
      color: t.surface,
      borderColor: t.primary.withValues(alpha: 0.65),
      borderWidth: 1.4,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top mechanical drone feed bar
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                color: audio.isPlaying ? t.primary : t.textMuted,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    audio.isPlaying
                        ? 'REC // CAM-01 • LIVE FEED'
                        : 'CAM-01 // STANDBY',
                    maxLines: 1,
                    style: t.monoFont(TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: t.primary,
                    )),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'R6 // OPS',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: t.secondary,
                )),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Main operator camera with reticle brackets
          SizedBox(
            height: 205,
            width: double.infinity,
            child: R6MechanicalReticle(
              isPlaying: audio.isPlaying,
              color: t.primary,
              child: ClipPath(
                clipper: const TornEdgeClipper(notch: 7),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgs.isNotEmpty)
                      Image.asset(
                        imgs[0],
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -0.62),
                        cacheWidth: 900,
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.52, 1.0],
                          colors: [
                            t.bg.withValues(alpha: 0.16),
                            t.bg.withValues(alpha: 0.36),
                            t.bg.withValues(alpha: 0.94),
                          ],
                        ),
                      ),
                    ),
                    // Top-left operator badge
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        color: t.bg.withValues(alpha: 0.82),
                        child: Text(
                          'OP-01 // TARGET LOCK',
                          style: t.monoFont(TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            color: t.secondary,
                          )),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.heroTag,
                            style: t.monoFont(TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3,
                              color: t.primary,
                            )),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              t.heroTitle,
                              style: t.headingFont(TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                height: 1.05,
                                color: t.textPrimary,
                              )),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track != null
                                ? 'OBJETIVO: ${track.title}'
                                : '${audio.allTracks.length} PISTAS TÁCTICAS',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.monoFont(TextStyle(
                              fontSize: 10,
                              color: t.textPrimary.withValues(alpha: 0.86),
                            )),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Dual operator intel cams
          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _operatorFeed(t, imgs[1], 'CAM-02 // INTEL', t.primary)),
                const SizedBox(width: 8),
                Expanded(child: _operatorFeed(t, imgs[2], 'CAM-03 // BREACH', t.secondary)),
              ],
            ),
          const SizedBox(height: 12),

          // Mechanical notched buttons (>=48dp)
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TactileInteractive(
                  onTap: onPlayToggle,
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: pressed
                          ? t.primary.withValues(alpha: 0.85)
                          : t.primary,
                      shape: const TacticalNotchBorder(notch: 8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(
                          isPlaying: audio.isPlaying,
                          size: 22,
                          color: t.bg,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'DETENER' : 'DESPLEGAR',
                          style: t.monoFont(TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: t.bg,
                          )),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TactileInteractive(
                  onTap: onShuffle,
                  pressedScale: t.motion.pressedScale,
                  duration: t.motion.duration,
                  curve: t.motion.curve,
                  builder: (_, pressed, _) => Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: pressed ? t.surfaceHigh : t.surfaceLow,
                      shape: TacticalNotchBorder(
                        notch: 8,
                        side: BorderSide(color: t.primary, width: 1.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked
                              ? Icons.lock_rounded
                              : Icons.shuffle_rounded,
                          size: 18,
                          color: t.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: t.monoFont(TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          )),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _operatorFeed(
    AppThemeTokens t,
    String asset,
    String label,
    Color accent,
  ) {
    return ClipPath(
      clipper: const TornEdgeClipper(notch: 6),
      child: SizedBox(
        height: 86,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.58),
              cacheWidth: 480,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, t.bg.withValues(alpha: 0.88)],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 5,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exclusive Rainbow Six (Zofia) NowPlaying tactical camera stage.
class R6TacticalPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const R6TacticalPlayerStage({
    super.key,
    required this.tokens,
    required this.audio,
    required this.track,
    this.enableHero = false,
  });

  Widget _coverImage() {
    if (track == null || track!.thumbnailUrl.isEmpty) {
      return Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.gps_fixed_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder: (_, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: CircularProgressIndicator(strokeWidth: 2, color: tokens.primary),
      ),
      errorWidget: (_, _, _) => Container(
        color: tokens.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 44, color: tokens.textMuted),
      ),
    );
    if (!enableHero) return img;
    return Hero(tag: 'cover_${track!.videoId}', child: img);
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.fiber_manual_record, size: 10, color: t.primary),
                const SizedBox(width: 5),
                Text(
                  audio.isBuffering ? 'SYNC // BUFFERING' : 'REC // CAM-01',
                  style: t.monoFont(TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: t.primary,
                    letterSpacing: 1.2,
                  )),
                ),
              ],
            ),
            Text(
              'TEAM RAINBOW',
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: t.secondary,
              )),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1.04,
              child: R6MechanicalReticle(
                isPlaying: audio.isPlaying,
                color: t.primary,
                child: ClipPath(
                  clipper: const TornEdgeClipper(notch: 7),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _coverImage(),
                      if (audio.isBuffering)
                        Container(
                          color: t.bg.withValues(alpha: 0.55),
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: t.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(left: BorderSide(color: t.primary, width: 3)),
                ),
                child: Text(
                  'CODEC: ${audio.activeCodec}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(fontSize: 9.5, color: t.textPrimary)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  border: Border(left: BorderSide(color: t.secondary, width: 3)),
                ),
                child: Text(
                  audio.eqEnabled
                      ? 'EQ: ENGAGED'
                      : 'NORM: ${audio.normalizeLoudness ? 'LOCKED' : 'OFF'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(fontSize: 9.5, color: t.secondary)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.title ?? 'Sin pista activa',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              height: 1.08,
              color: t.textPrimary,
            )),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            track?.displayArtist ?? 'Elige una canción',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(
              fontSize: 11.5,
              color: t.secondary,
            )),
          ),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: ShapeDecoration(
              color: Colors.redAccent.withValues(alpha: 0.14),
              shape: TacticalNotchBorder(
                notch: 6,
                side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.85)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    audio.lastError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFFFFB4B4),
                    )),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    if (audio.currentIndex >= 0) {
                      audio.playAt(audio.currentIndex);
                    }
                  },
                  icon: Icon(Icons.refresh_rounded, size: 16, color: t.primary),
                  label: Text(
                    'Reintentar',
                    style: t.monoFont(TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: t.primary,
                    )),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
