import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 1. MARIN KITAGAWA — Gyaru Pop Magazine + Twinkling 4-Point Sparkles
// =============================================================================

class _GyaruSparkleOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color pinkColor;
  final Color goldColor;

  const _GyaruSparkleOverlay({
    required this.isPlaying,
    required this.pinkColor,
    required this.goldColor,
  });

  @override
  State<_GyaruSparkleOverlay> createState() => _GyaruSparkleOverlayState();
}

class _GyaruSparkleOverlayState extends State<_GyaruSparkleOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _GyaruSparkleOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (!mounted) return;
    final shouldRun = widget.isPlaying &&
        _isForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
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
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _GyaruSparklePainter(
            progress: _ctrl.value,
            pinkColor: widget.pinkColor,
            goldColor: widget.goldColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _GyaruSparklePainter extends CustomPainter {
  final double progress;
  final Color pinkColor;
  final Color goldColor;
  final bool active;

  const _GyaruSparklePainter({
    required this.progress,
    required this.pinkColor,
    required this.goldColor,
    required this.active,
  });

  static const _pts = [
    Offset(0.12, 0.14),
    Offset(0.88, 0.12),
    Offset(0.20, 0.84),
    Offset(0.84, 0.78),
    Offset(0.50, 0.08),
    Offset(0.92, 0.45),
    Offset(0.08, 0.50),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < _pts.length; i++) {
      final p = Offset(_pts[i].dx * size.width, _pts[i].dy * size.height);
      final wave = active
          ? 0.35 + 0.65 * (0.5 + 0.5 * math.sin(progress * 2 * math.pi + i * 1.1))
          : 0.35;
      final r = (6.0 + (i % 3) * 2.5) * wave;
      final color = (i.isEven ? goldColor : pinkColor).withValues(alpha: 0.75 * wave);
      final path = Path()
        ..moveTo(p.dx, p.dy - r)
        ..quadraticBezierTo(p.dx, p.dy, p.dx + r, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r)
        ..quadraticBezierTo(p.dx, p.dy, p.dx - r, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _GyaruSparklePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class MarinHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const MarinHomeHero({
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
      decoration: BoxDecoration(
        color: t.surfaceLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.primary, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: t.secondary.withValues(alpha: 0.45),
            offset: const Offset(4, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned.fill(
              child: _GyaruSparkleOverlay(
                isPlaying: audio.isPlaying,
                pinkColor: t.primary,
                goldColor: t.secondary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Gyaru Magazine Masthead
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: t.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '★ BISQUE // VOL.01',
                          style: t.monoFont(const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 1.0,
                          )),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.secondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'GYARU POP',
                          style: t.monoFont(const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          )),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Magazine Collage
                  SizedBox(
                    height: 214,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.secondary, width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    imgs[0],
                                    fit: BoxFit.cover,
                                    alignment: const Alignment(0, -0.5),
                                    cacheWidth: 640,
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          t.bg.withValues(alpha: 0.88),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 10,
                                    right: 10,
                                    bottom: 10,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'MARIN\nKITAGAWA',
                                          style: t.headingFont(TextStyle(
                                            fontSize: 22,
                                            height: 0.98,
                                            fontWeight: FontWeight.w900,
                                            color: t.textPrimary,
                                          )),
                                        ),
                                        if (track != null) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.monoFont(TextStyle(
                                              fontSize: 10,
                                              color: t.secondary,
                                            )),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 4,
                          child: Column(
                            children: [
                              Expanded(
                                child: _StickerCard(
                                  asset: imgs.length > 1 ? imgs[1] : imgs[0],
                                  tag: 'COSPLAY',
                                  tokens: t,
                                  angle: 0.02,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: _StickerCard(
                                  asset: imgs.length > 2 ? imgs[2] : imgs[0],
                                  tag: 'STUDIO',
                                  tokens: t,
                                  angle: -0.02,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Controls >= 48dp
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TactileInteractive(
                          onTap: onPlayToggle,
                          pressedScale: t.motion.pressedScale,
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.primary,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: t.secondary,
                                  offset: const Offset(3, 3),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  audio.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isPlaying ? 'PAUSAR ★' : 'ESCUCHAR ★',
                                  style: t.headingFont(const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.secondary, width: 1.5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  audio.isCurrentQueueLocked
                                      ? Icons.lock_rounded
                                      : Icons.shuffle_rounded,
                                  color: t.secondary,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isCurrentQueueLocked ? 'FIJA' : 'MIX',
                                  style: t.monoFont(TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _StickerCard extends StatelessWidget {
  final String asset;
  final String tag;
  final AppThemeTokens tokens;
  final double angle;

  const _StickerCard({
    required this.asset,
    required this.tag,
    required this.tokens,
    required this.angle,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.5),
                cacheWidth: 420,
              ),
              Positioned(
                left: 5,
                bottom: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  color: tokens.primary,
                  child: Text(
                    tag,
                    style: tokens.monoFont(const TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    )),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MarinPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const MarinPlayerStage({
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
      placeholder: (_, _) => Container(color: tokens.surface),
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
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: _GyaruSparkleOverlay(
              isPlaying: audio.isPlaying,
              pinkColor: t.primary,
              goldColor: t.secondary,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 0.92,
                  child: Transform.rotate(
                    angle: -0.025,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 26),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF5FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.primary, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: t.secondary.withValues(alpha: 0.55),
                            offset: const Offset(5, 5),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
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
            ),
            const SizedBox(height: 14),
            Text(
              track?.title ?? 'Sin pista activa',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 22,
                height: 1.08,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              '★ ${(track?.artist ?? 'COSPLAY STUDIO').toUpperCase()} ★',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.monoFont(TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: t.secondary,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _Wave3ErrorBar(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// 2. ZOEY HUNTR/X — K-Pop Demon Hunters Stage + Sweeping Neon Spotlights
// =============================================================================

class _StageSpotlightOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color cyanColor;
  final Color purpleColor;

  const _StageSpotlightOverlay({
    required this.isPlaying,
    required this.cyanColor,
    required this.purpleColor,
  });

  @override
  State<_StageSpotlightOverlay> createState() => _StageSpotlightOverlayState();
}

class _StageSpotlightOverlayState extends State<_StageSpotlightOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _StageSpotlightOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncAnimation();
  }

  void _syncAnimation() {
    if (!mounted) return;
    final shouldRun = widget.isPlaying &&
        _isForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun) {
      if (!_ctrl.isAnimating) _ctrl.repeat(reverse: true);
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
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
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _StageSpotlightPainter(
            progress: _ctrl.value,
            cyanColor: widget.cyanColor,
            purpleColor: widget.purpleColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _StageSpotlightPainter extends CustomPainter {
  final double progress;
  final Color cyanColor;
  final Color purpleColor;
  final bool active;

  const _StageSpotlightPainter({
    required this.progress,
    required this.cyanColor,
    required this.purpleColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = active ? 0.22 : 0.08;
    final sweep = (progress - 0.5) * size.width * 0.45;

    final leftBeam = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.36 + sweep, size.height)
      ..lineTo(size.width * 0.10 + sweep, size.height)
      ..close();
    canvas.drawPath(leftBeam, Paint()..color = cyanColor.withValues(alpha: alpha));

    final rightBeam = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width * 0.90 - sweep, size.height)
      ..lineTo(size.width * 0.64 - sweep, size.height)
      ..close();
    canvas.drawPath(
      rightBeam,
      Paint()..color = purpleColor.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _StageSpotlightPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class ZoeyHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const ZoeyHomeHero({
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
      decoration: BoxDecoration(
        color: t.surfaceLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.primary.withValues(alpha: 0.7), width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            Positioned.fill(
              child: _StageSpotlightOverlay(
                isPlaying: audio.isPlaying,
                cyanColor: t.primary,
                purpleColor: t.secondary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [t.primary, t.secondary],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'HUNTR/X // LIVE',
                          style: t.monoFont(const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                            letterSpacing: 1.1,
                          )),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'SHIN-KAL STAGE',
                        style: t.monoFont(TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: t.primary,
                        )),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Skewed stage hero
                  SizedBox(
                    height: 192,
                    child: ClipPath(
                      clipper: const SkewedCutClipper(slant: 16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            imgs[0],
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, 0.08),
                            cacheWidth: 640,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  t.bg.withValues(alpha: 0.9),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: 12,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'ZOEY STAGE',
                                  style: t.headingFont(TextStyle(
                                    fontSize: 26,
                                    height: 1.0,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                    color: t.primary,
                                  )),
                                ),
                                if (track != null)
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.monoFont(TextStyle(
                                      fontSize: 10.5,
                                      color: t.textPrimary,
                                    )),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 2 Backstage monitor frames
                  SizedBox(
                    height: 116,
                    child: Row(
                      children: [
                        Expanded(
                          child: _StageMonitorTile(
                            asset: imgs.length > 1 ? imgs[1] : imgs[0],
                            label: 'CAM // MAKNAE',
                            accent: t.primary,
                            tokens: t,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StageMonitorTile(
                            asset: imgs.length > 2 ? imgs[2] : imgs[0],
                            label: 'ENCORE // 03',
                            accent: t.secondary,
                            tokens: t,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Controls >= 48dp
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TactileInteractive(
                          onTap: onPlayToggle,
                          pressedScale: t.motion.pressedScale,
                          builder: (_, _, _) => ClipPath(
                            clipper: const SkewedCutClipper(slant: 10),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [t.primary, t.secondary],
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    audio.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.black,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    audio.isPlaying ? 'PAUSE SHOW' : 'START SHOW',
                                    style: t.headingFont(const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black,
                                    )),
                                  ),
                                ],
                              ),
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: t.primary.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  audio.isCurrentQueueLocked
                                      ? Icons.lock_rounded
                                      : Icons.shuffle_rounded,
                                  color: t.primary,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isCurrentQueueLocked ? 'FIJA' : 'SETLIST',
                                  style: t.monoFont(TextStyle(
                                    fontSize: 10.5,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _StageMonitorTile extends StatelessWidget {
  final String asset;
  final String label;
  final Color accent;
  final AppThemeTokens tokens;

  const _StageMonitorTile({
    required this.asset,
    required this.label,
    required this.accent,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.88),
              cacheWidth: 420,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.bg.withValues(alpha: 0.85),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 7,
              bottom: 5,
              child: Text(
                label,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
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

class ZoeyPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const ZoeyPlayerStage({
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
        child: Icon(Icons.bolt_rounded, size: 50, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      placeholder: (_, _) => Container(color: tokens.surface),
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
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: _StageSpotlightOverlay(
              isPlaying: audio.isPlaying,
              cyanColor: t.primary,
              purpleColor: t.secondary,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipPath(
                    clipper: const SkewedCutClipper(slant: 18),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [t.primary, t.secondary],
                        ),
                      ),
                      child: ClipPath(
                        clipper: const SkewedCutClipper(slant: 15),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _coverImage(),
                            if (audio.isBuffering)
                              Container(
                                color: t.bg.withValues(alpha: 0.6),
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
            ),
            const SizedBox(height: 14),
            Text(
              'HUNTR/X // SHIN-KAL LIVE',
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: t.primary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.title ?? 'Sin pista en escenario',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 23,
                height: 1.05,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.artist ?? 'Zoey • KPop Demon Hunters',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(
                fontSize: 12.5,
                color: t.textMuted,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _Wave3ErrorBar(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

class _Wave3ErrorBar extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _Wave3ErrorBar({
    required this.tokens,
    required this.audio,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              audio.lastError!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tokens.monoFont(const TextStyle(
                fontSize: 10,
                color: Colors.redAccent,
              )),
            ),
          ),
          if (track != null)
            TextButton(
              onPressed: () {
                if (audio.currentIndex >= 0) {
                  audio.playAt(audio.currentIndex);
                }
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 36),
                foregroundColor: tokens.textPrimary,
              ),
              child: const Text('REINTENTAR'),
            ),
        ],
      ),
    );
  }
}
