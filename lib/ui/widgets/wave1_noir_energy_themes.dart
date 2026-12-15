import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';

// =============================================================================
// 3. BLACK CAT — 35mm Noir Filmstrip + Scrolling Sprockets + Pink Lasers
// =============================================================================

class _NoirFilmstripRail extends StatefulWidget {
  final bool isPlaying;
  final Color accent;
  final Widget child;

  const _NoirFilmstripRail({
    required this.isPlaying,
    required this.accent,
    required this.child,
  });

  @override
  State<_NoirFilmstripRail> createState() => _NoirFilmstripRailState();
}

class _NoirFilmstripRailState extends State<_NoirFilmstripRail>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _NoirFilmstripRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying &&
        _inForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.78),
        border: Border.all(color: widget.accent.withValues(alpha: 0.65), width: 1.2),
      ),
      child: Row(
        children: [
          _sprocketStrip(),
          Expanded(child: widget.child),
          _sprocketStrip(),
        ],
      ),
    );
  }

  Widget _sprocketStrip() {
    return ClipRect(
      child: SizedBox(
        width: 16,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, _) => CustomPaint(
              painter: _SprocketStripPainter(
                offset: _ctrl.value,
                accent: widget.accent,
                active: widget.isPlaying,
              ),
              size: const Size(16, double.infinity),
            ),
          ),
        ),
      ),
    );
  }
}

class _SprocketStripPainter extends CustomPainter {
  final double offset;
  final Color accent;
  final bool active;

  const _SprocketStripPainter({
    required this.offset,
    required this.accent,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const step = 22.0;
    final shift = active ? (offset * step) : 0.0;
    final fill = Paint()..color = accent.withValues(alpha: active ? 0.34 : 0.18);
    final stroke = Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (double y = -step + shift; y < size.height + step; y += step) {
      final r = Rect.fromLTWH(4, y, 8, 11);
      if (r.bottom >= 0 && r.top <= size.height) {
        canvas.drawRect(r, fill);
        canvas.drawRect(r, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SprocketStripPainter oldDelegate) =>
      oldDelegate.offset != offset || oldDelegate.active != active;
}

class BlackCatHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const BlackCatHomeHero({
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.primary.withValues(alpha: 0.7), width: 1.3),
        boxShadow: [BoxShadow(color: t.primary.withValues(alpha: 0.35), offset: const Offset(4, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '35MM // REEL 09',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: t.primary,
                )),
              ),
              const Spacer(),
              Text(
                audio.isPlaying ? '● ROLLING' : 'NOIR EDITION',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: t.secondary,
                )),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 35mm widescreen letterbox filmstrip
          SizedBox(
            height: 205,
            child: _NoirFilmstripRail(
              isPlaying: audio.isPlaying,
              accent: t.primary,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                child: Column(
                  children: [
                    Container(height: 1.2, color: t.primary.withValues(alpha: 0.85)),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (imgs.isNotEmpty)
                            Image.asset(
                              imgs[0],
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.58),
                              cacheWidth: 900,
                            ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  t.bg.withValues(alpha: 0.92),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            right: 10,
                            bottom: 8,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    t.heroTitle,
                                    style: GoogleFonts.bodoniModa(
                                      fontSize: 28,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w700,
                                      color: t.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  track != null
                                      ? 'SCENE: ${track.title}'
                                      : '${audio.allTracks.length} TRACKS IN VAULT',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.monoFont(TextStyle(fontSize: 10, color: t.primary)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(height: 1.2, color: t.primary.withValues(alpha: 0.85)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _noirStill(t, imgs[1], 'FRAME 02')),
                const SizedBox(width: 8),
                Expanded(child: _noirStill(t, imgs[2], 'FRAME 03')),
              ],
            ),
          const SizedBox(height: 12),

          // Sharp 0px couture buttons (>=48dp)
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
                    color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: Colors.black),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'PROYECTAR',
                          style: t.monoFont(const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            color: Colors.black,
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
                    decoration: BoxDecoration(
                      color: pressed ? t.surfaceHigh : Colors.black,
                      border: Border.all(color: t.primary, width: 1.2),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked ? Icons.lock_rounded : Icons.shuffle_rounded,
                          size: 17,
                          color: t.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'AZAR',
                          style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.textPrimary)),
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

  Widget _noirStill(AppThemeTokens t, String asset, String label) {
    return Container(
      height: 84,
      decoration: BoxDecoration(border: Border.all(color: t.primary.withValues(alpha: 0.55))),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.58), cacheWidth: 480),
          Positioned(
            left: 6,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              color: Colors.black.withValues(alpha: 0.8),
              child: Text(label, style: t.monoFont(TextStyle(fontSize: 8.5, color: t.primary))),
            ),
          ),
        ],
      ),
    );
  }
}

class BlackCatPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const BlackCatPlayerStage({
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
        child: Icon(Icons.movie_filter_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
    return enableHero ? Hero(tag: 'cover_${track!.videoId}', child: img) : img;
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.98,
              child: _NoirFilmstripRail(
                isPlaying: audio.isPlaying,
                accent: t.primary,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(height: 1.4, color: t.primary.withValues(alpha: 0.8)),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _coverImage(),
                            if (audio.isBuffering)
                              Container(
                                color: Colors.black.withValues(alpha: 0.6),
                                alignment: Alignment.center,
                                child: CircularProgressIndicator(strokeWidth: 2.4, color: t.primary),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(height: 1.4, color: t.primary.withValues(alpha: 0.8)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.bodoniModa(
            fontSize: 25,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w700,
            height: 1.12,
            color: t.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.displayArtist ?? 'Elige una canción').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.monoFont(TextStyle(fontSize: 11, letterSpacing: 1.8, color: t.primary)),
        ),
        if (audio.lastError != null) _noirErrorRetry(t, audio),
      ],
    );
  }
}

// =============================================================================
// 4. GOKU UI — Ultra Instinct Counter-Rotating Ki Aura Rings + Skewed Scouter
// =============================================================================

class _GokuKiRings extends StatefulWidget {
  final bool isPlaying;
  final Color primaryColor;
  final Color secondaryColor;
  final Widget child;

  const _GokuKiRings({
    required this.isPlaying,
    required this.primaryColor,
    required this.secondaryColor,
    required this.child,
  });

  @override
  State<_GokuKiRings> createState() => _GokuKiRingsState();
}

class _GokuKiRingsState extends State<_GokuKiRings>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _GokuKiRings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg == _inForeground) return;
    _inForeground = fg;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying &&
        _inForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!shouldRun && _ctrl.isAnimating) {
      _ctrl.stop();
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
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => CustomPaint(
                  painter: _GokuKiPainter(
                    angle: _ctrl.value * math.pi * 2,
                    active: widget.isPlaying,
                    primary: widget.primaryColor,
                    secondary: widget.secondaryColor,
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(18), child: widget.child),
      ],
    );
  }
}

class _GokuKiPainter extends CustomPainter {
  final double angle;
  final bool active;
  final Color primary;
  final Color secondary;

  const _GokuKiPainter({
    required this.angle,
    required this.active,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 4;

    // Outer clockwise dashed Ki ring
    final outer = Paint()
      ..color = secondary.withValues(alpha: active ? 0.72 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    const segs = 10;
    const sweep = (math.pi * 2 / segs) * 0.55;
    for (int i = 0; i < segs; i++) {
      final start = angle + (math.pi * 2 / segs) * i;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, sweep, false, outer);
    }

    // Inner counter-clockwise silver/cyan ring
    final inner = Paint()
      ..color = primary.withValues(alpha: active ? 0.85 : 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (int i = 0; i < 6; i++) {
      final start = -angle * 1.4 + (math.pi * 2 / 6) * i;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r - 9), start, 0.65, false, inner);
    }
  }

  @override
  bool shouldRepaint(covariant _GokuKiPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.active != active;
}

class GokuHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const GokuHomeHero({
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.primary.withValues(alpha: 0.65), width: 1.4),
        boxShadow: [
          BoxShadow(color: t.primary.withValues(alpha: 0.22), blurRadius: 20),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(-0.18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  color: t.primary,
                  child: Text(
                    audio.isPlaying ? 'ULTRA INSTINCT // ON' : 'KI // STANDBY',
                    style: t.monoFont(TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: t.bg,
                    )),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'SCOUTER // ∞',
                style: t.monoFont(TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: t.secondary)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Centered circular Ki aura portrait
          SizedBox(
            height: 196,
            width: 196,
            child: _GokuKiRings(
              isPlaying: audio.isPlaying,
              primaryColor: t.primary,
              secondaryColor: t.secondary,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: t.primary, width: 2.2),
                ),
                child: ClipOval(
                  child: imgs.isNotEmpty
                      ? Image.asset(
                          imgs[0],
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.58),
                          cacheWidth: 640,
                        )
                      : Container(color: t.surfaceLow),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t.heroTitle,
              style: t.headingFont(TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
                color: t.textPrimary,
              )),
            ),
          ),
          Text(
            track != null ? 'KI SYNC: ${track.title}' : '${audio.allTracks.length} PISTAS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.monoFont(TextStyle(fontSize: 10.5, color: t.secondary)),
          ),
          const SizedBox(height: 12),

          if (imgs.length >= 3)
            Row(
              children: [
                Expanded(child: _kiStrip(t, imgs[1], 'AURA // 02')),
                const SizedBox(width: 8),
                Expanded(child: _kiStrip(t, imgs[2], 'LIMIT // 03')),
              ],
            ),
          const SizedBox(height: 12),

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
                    decoration: BoxDecoration(
                      color: pressed ? t.primary.withValues(alpha: 0.85) : t.primary,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedPlayPauseIcon(isPlaying: audio.isPlaying, size: 22, color: t.bg),
                        const SizedBox(width: 8),
                        Text(
                          audio.isPlaying ? 'PAUSAR' : 'DESPERTAR',
                          style: t.monoFont(TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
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
                    decoration: BoxDecoration(
                      color: pressed ? t.surfaceHigh : t.surfaceLow,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: t.secondary, width: 1.3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          audio.isCurrentQueueLocked ? Icons.lock_rounded : Icons.shuffle_rounded,
                          size: 18,
                          color: t.secondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MEZCLAR',
                          style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.textPrimary)),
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

  Widget _kiStrip(AppThemeTokens t, String asset, String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 82,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, alignment: const Alignment(0, -0.58), cacheWidth: 480),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, t.bg.withValues(alpha: 0.85)],
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 5,
              child: Text(label, style: t.monoFont(TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: t.primary))),
            ),
          ],
        ),
      ),
    );
  }
}

class GokuPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const GokuPlayerStage({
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
        child: Icon(Icons.auto_awesome_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
    return enableHero ? Hero(tag: 'cover_${track!.videoId}', child: img) : img;
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: _GokuKiRings(
                isPlaying: audio.isPlaying,
                primaryColor: t.primary,
                secondaryColor: t.secondary,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: t.primary, width: 2.4),
                    boxShadow: [
                      BoxShadow(color: t.primary.withValues(alpha: 0.35), blurRadius: 20),
                    ],
                  ),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _coverImage(),
                        if (audio.isBuffering)
                          Container(
                            color: t.bg.withValues(alpha: 0.55),
                            alignment: Alignment.center,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: t.secondary),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(-0.14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: t.surface.withValues(alpha: 0.88),
              border: Border(
                left: BorderSide(color: t.primary, width: 3.5),
                right: BorderSide(color: t.secondary.withValues(alpha: 0.7), width: 1.5),
              ),
            ),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(0.14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track?.title ?? 'Sin pista activa',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.headingFont(TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.08,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'KI SYNC • ${track?.displayArtist ?? 'Elige una canción'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.primary)),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (audio.lastError != null) _noirErrorRetry(t, audio),
      ],
    );
  }
}

Widget _noirErrorRetry(AppThemeTokens t, AudioController audio) {
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              audio.lastError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.monoFont(const TextStyle(fontSize: 10.5, color: Color(0xFFFFB4B4))),
            ),
          ),
          TextButton.icon(
            onPressed: () {
              if (audio.currentIndex >= 0) audio.playAt(audio.currentIndex);
            },
            icon: Icon(Icons.refresh_rounded, size: 16, color: t.primary),
            label: Text('Reintentar', style: t.monoFont(TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.primary))),
          ),
        ],
      ),
    ),
  );
}
