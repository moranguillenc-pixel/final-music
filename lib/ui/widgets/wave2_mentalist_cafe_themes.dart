import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 5. PATRICK JANE — CBI Evidence Board + Hypnotic Brass Pendulum
// =============================================================================

class _BrassPendulumWidget extends StatefulWidget {
  final bool isPlaying;
  final Color brassColor;
  final Color crimsonColor;
  final double height;

  const _BrassPendulumWidget({
    required this.isPlaying,
    required this.brassColor,
    required this.crimsonColor,
    this.height = 56,
  });

  @override
  State<_BrassPendulumWidget> createState() => _BrassPendulumWidgetState();
}

class _BrassPendulumWidgetState extends State<_BrassPendulumWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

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
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _BrassPendulumWidget oldWidget) {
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
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => CustomPaint(
            painter: _BrassPendulumPainter(
              phase: _ctrl.value,
              brassColor: widget.brassColor,
              crimsonColor: widget.crimsonColor,
              active: widget.isPlaying,
            ),
          ),
        ),
      ),
    );
  }
}

class _BrassPendulumPainter extends CustomPainter {
  final double phase;
  final Color brassColor;
  final Color crimsonColor;
  final bool active;

  const _BrassPendulumPainter({
    required this.phase,
    required this.brassColor,
    required this.crimsonColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, 4);
    final length = size.height - 14;
    final maxAngle = active ? 0.52 : 0.0;
    final theta = math.sin(phase * 2 * math.pi) * maxAngle;

    // Subtle swing arc guide
    final arcPaint = Paint()
      ..color = brassColor.withValues(alpha: 0.2)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawArc(
      Rect.fromCircle(center: pivot, radius: length),
      math.pi / 2 - 0.58,
      1.16,
      false,
      arcPaint,
    );

    final bob = Offset(
      pivot.dx + math.sin(theta) * length,
      pivot.dy + math.cos(theta) * length,
    );

    // Chain
    canvas.drawLine(
      pivot,
      bob,
      Paint()
        ..color = brassColor.withValues(alpha: 0.75)
        ..strokeWidth = 1.4,
    );

    // Pocket watch bob
    canvas.drawCircle(
      bob,
      7.5,
      Paint()..color = brassColor,
    );
    canvas.drawCircle(
      bob,
      4.0,
      Paint()..color = crimsonColor.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _BrassPendulumPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.active != active;
}

class PatrickJaneHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const PatrickJaneHomeHero({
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
        color: t.surfaceLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.primary.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // CBI Case File header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  border: Border.all(color: t.primary),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  'CBI // SACRAMENTO',
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: t.primary,
                    letterSpacing: 1.1,
                  )),
                ),
              ),
              const Spacer(),
              Text(
                'RED JOHN FILE',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: t.secondary,
                  letterSpacing: 1.1,
                )),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Case board photos
          SizedBox(
            height: 176,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    imgs[0],
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.58),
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
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PATRICK JANE',
                          style: t.headingFont(TextStyle(
                            fontSize: 25,
                            height: 1.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            color: t.textPrimary,
                          )),
                        ),
                        if (track != null)
                          Text(
                            'PISTA ACTUAL: ${track.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.monoFont(TextStyle(
                              fontSize: 10,
                              color: t.primary,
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

          // Pinned clues row
          SizedBox(
            height: 110,
            child: Row(
              children: [
                Expanded(
                  child: _CluePolaroid(
                    asset: imgs.length > 1 ? imgs[1] : imgs[0],
                    label: 'CLUE #02',
                    tokens: t,
                  ),
                ),
                Container(
                  width: 18,
                  height: 1.5,
                  color: t.secondary.withValues(alpha: 0.75),
                ),
                Expanded(
                  child: _CluePolaroid(
                    asset: imgs.length > 2 ? imgs[2] : imgs[0],
                    label: 'CLUE #03',
                    tokens: t,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Buttons >= 48dp
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TactileInteractive(
                  onTap: onPlayToggle,
                  pressedScale: t.motion.pressedScale,
                  builder: (_, __, ___) => Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(6),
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
                          audio.isPlaying ? 'PAUSAR CASO' : 'REPRODUCIR',
                          style: t.monoFont(const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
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
                  builder: (_, __, ___) => Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: t.secondary.withValues(alpha: 0.75),
                      ),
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
                          audio.isCurrentQueueLocked ? 'FIJA' : 'DEDUCCIÓN',
                          style: t.monoFont(TextStyle(
                            fontSize: 10,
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
}

class _CluePolaroid extends StatelessWidget {
  final String asset;
  final String label;
  final AppThemeTokens tokens;

  const _CluePolaroid({
    required this.asset,
    required this.label,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.78),
              cacheWidth: 420,
            ),
            Positioned(
              left: 6,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                color: Colors.black.withValues(alpha: 0.72),
                child: Text(
                  label,
                  style: tokens.monoFont(TextStyle(
                    fontSize: 8.5,
                    color: tokens.primary,
                    fontWeight: FontWeight.w700,
                  )),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PatrickJanePlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const PatrickJanePlayerStage({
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
        child: Icon(Icons.visibility_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: tokens.surface),
      errorWidget: (_, __, ___) => Container(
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
        // Live swinging brass pocket-watch pendulum
        _BrassPendulumWidget(
          isPlaying: audio.isPlaying,
          brassColor: t.primary,
          crimsonColor: t.secondary,
          height: 46,
        ),
        const SizedBox(height: 6),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.surfaceLow,
                  border: Border.all(
                    color: t.primary,
                    width: 2.2,
                  ),
                ),
                child: ClipOval(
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
        const SizedBox(height: 12),
        Text(
          'OBSERVATION // DEDUCTION',
          style: t.monoFont(TextStyle(
            fontSize: 9.5,
            letterSpacing: 1.5,
            color: t.primary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.title ?? 'Sin expediente activo',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 22,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.artist ?? 'THE MENTALIST • CBI',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyFont(TextStyle(
            fontSize: 12.5,
            color: t.textMuted,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _MentalistErrorBar(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

// =============================================================================
// 6. AKANE HOUOUJI — Café Terrace Familia + Rising Espresso Steam & Vinyl
// =============================================================================

class _CoffeeSteamOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color steamColor;
  final double height;

  const _CoffeeSteamOverlay({
    required this.isPlaying,
    required this.steamColor,
    this.height = 38,
  });

  @override
  State<_CoffeeSteamOverlay> createState() => _CoffeeSteamOverlayState();
}

class _CoffeeSteamOverlayState extends State<_CoffeeSteamOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _CoffeeSteamOverlay oldWidget) {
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
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => CustomPaint(
            painter: _CoffeeSteamPainter(
              progress: _ctrl.value,
              steamColor: widget.steamColor,
              active: widget.isPlaying,
            ),
          ),
        ),
      ),
    );
  }
}

class _CoffeeSteamPainter extends CustomPainter {
  final double progress;
  final Color steamColor;
  final bool active;

  const _CoffeeSteamPainter({
    required this.progress,
    required this.steamColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = active ? 0.42 : 0.14;
    final paint = Paint()
      ..color = steamColor.withValues(alpha: alpha)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 4; i++) {
      final baseX = size.width * (0.24 + i * 0.17);
      final phase = (progress * 2 * math.pi) + i * 1.3;
      final path = Path();
      for (double t = 0; t <= 1.0; t += 0.1) {
        final y = size.height * (1.0 - t);
        final x = baseX + math.sin(phase + t * 4.2) * 7.0;
        if (t == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CoffeeSteamPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class AkaneHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const AkaneHomeHero({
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
        color: t.surfaceLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.primary.withValues(alpha: 0.5), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Café Familia acoustic chalkboard header
          Row(
            children: [
              Icon(Icons.coffee_rounded, size: 16, color: t.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'CAFÉ TERRACE FAMILIA // LIVE SET',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: t.primary,
                    letterSpacing: 1.1,
                  )),
                ),
              ),
              Text(
                audio.isPlaying ? '♪ ACOUSTIC' : '☕ OPEN',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  color: t.textMuted,
                )),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Arched main portrait + 2 café menu cards
          SizedBox(
            height: 214,
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: ClipPath(
                    clipper: const ArchClipper(bottomRadius: 12),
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
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Akane Hououji',
                                style: t.headingFont(TextStyle(
                                  fontSize: 22,
                                  height: 1.05,
                                  fontWeight: FontWeight.w700,
                                  color: t.textPrimary,
                                )),
                              ),
                              if (track != null)
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.monoFont(TextStyle(
                                    fontSize: 10,
                                    color: t.primary,
                                  )),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: Column(
                    children: [
                      Expanded(
                        child: _CafePhotoTile(
                          asset: imgs.length > 1 ? imgs[1] : imgs[0],
                          label: 'ESPRESSO',
                          tokens: t,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _CafePhotoTile(
                          asset: imgs.length > 2 ? imgs[2] : imgs[0],
                          label: 'GUITARRA',
                          tokens: t,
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
                  builder: (_, __, ___) => Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(14),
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
                          audio.isPlaying ? 'PAUSAR SET' : 'TOCAR SET',
                          style: t.bodyFont(const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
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
                  builder: (_, __, ___) => Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: t.primary.withValues(alpha: 0.55),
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
                          audio.isCurrentQueueLocked ? 'FIJA' : 'MENÚ',
                          style: t.monoFont(TextStyle(
                            fontSize: 11,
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
}

class _CafePhotoTile extends StatelessWidget {
  final String asset;
  final String label;
  final AppThemeTokens tokens;

  const _CafePhotoTile({
    required this.asset,
    required this.label,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.5),
              cacheWidth: 420,
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    tokens.bg.withValues(alpha: 0.8),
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
                  fontWeight: FontWeight.w700,
                  color: tokens.primary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AkanePlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const AkanePlayerStage({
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
        child: Icon(Icons.music_note_rounded, size: 48, color: tokens.primary),
      );
    }
    final img = CachedNetworkImage(
      imageUrl: track!.thumbnailUrl,
      memCacheWidth: 640,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: tokens.surface),
      errorWidget: (_, __, ___) => Container(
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
        _CoffeeSteamOverlay(
          isPlaying: audio.isPlaying,
          steamColor: t.primary,
          height: 30,
        ),
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1.0,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: t.surfaceLow,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(130),
                    bottom: Radius.circular(16),
                  ),
                  border: Border.all(
                    color: t.primary.withValues(alpha: 0.75),
                    width: 1.6,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(124),
                    bottom: Radius.circular(11),
                  ),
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
        const SizedBox(height: 12),
        Text(
          'CAFÉ FAMILIA • ACOUSTIC SESSION',
          style: t.monoFont(TextStyle(
            fontSize: 9.5,
            letterSpacing: 1.4,
            color: t.primary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.title ?? 'Sin pista en reproducción',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.artist ?? 'Akane Hououji',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyFont(TextStyle(
            fontSize: 12.5,
            color: t.textMuted,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _MentalistErrorBar(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

class _MentalistErrorBar extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _MentalistErrorBar({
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
        borderRadius: BorderRadius.circular(6),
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
