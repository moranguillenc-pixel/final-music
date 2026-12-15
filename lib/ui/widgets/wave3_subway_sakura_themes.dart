import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 5. SHIN HAE-IN — Last Train Midnight Subway + Passing Neon Light Streaks
// =============================================================================

class _SubwayStreaksOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color violetColor;
  final Color crimsonColor;

  const _SubwayStreaksOverlay({
    required this.isPlaying,
    required this.violetColor,
    required this.crimsonColor,
  });

  @override
  State<_SubwayStreaksOverlay> createState() => _SubwayStreaksOverlayState();
}

class _SubwayStreaksOverlayState extends State<_SubwayStreaksOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _SubwayStreaksOverlay oldWidget) {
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
          painter: _SubwayStreaksPainter(
            progress: _ctrl.value,
            violetColor: widget.violetColor,
            crimsonColor: widget.crimsonColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _SubwayStreaksPainter extends CustomPainter {
  final double progress;
  final Color violetColor;
  final Color crimsonColor;
  final bool active;

  const _SubwayStreaksPainter({
    required this.progress,
    required this.violetColor,
    required this.crimsonColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = active ? 0.45 : 0.14;
    for (int i = 0; i < 6; i++) {
      final y = size.height * (0.14 + i * 0.145);
      final len = 46.0 + (i % 3) * 34.0;
      final t = (progress + i * 0.23) % 1.0;
      final x = size.width + len - t * (size.width + len * 2);
      final paint = Paint()
        ..color = (i.isEven ? violetColor : crimsonColor).withValues(alpha: alpha)
        ..strokeWidth = i.isEven ? 2.0 : 1.3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, y), Offset(x + len, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SubwayStreaksPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class ShinHaeinHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const ShinHaeinHomeHero({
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
        border: Border.all(color: t.primary.withValues(alpha: 0.65), width: 1.4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            Positioned.fill(
              child: _SubwayStreaksOverlay(
                isPlaying: audio.isPlaying,
                violetColor: t.primary,
                crimsonColor: t.secondary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Midnight Subway Destination Board
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.secondary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'LINE 02 // 23:58',
                          style: t.monoFont(const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          )),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'LAST TRAIN • INDIE ROCK',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.monoFont(TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: t.primary,
                            letterSpacing: 1.0,
                          )),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Subway window frame
                  SizedBox(
                    height: 176,
                    child: ClipPath(
                      clipper: const SkewedCutClipper(slant: 14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            imgs[0],
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -0.45),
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
                                  'SHIN HAE-IN',
                                  style: t.headingFont(TextStyle(
                                    fontSize: 25,
                                    height: 1.0,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w800,
                                    color: t.textPrimary,
                                  )),
                                ),
                                if (track != null)
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.monoFont(TextStyle(
                                      fontSize: 10.5,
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

                  // 2 Ticket stub tiles
                  SizedBox(
                    height: 110,
                    child: Row(
                      children: [
                        Expanded(
                          child: _TicketStubTile(
                            asset: imgs.length > 1 ? imgs[1] : imgs[0],
                            label: 'STATION 02',
                            tokens: t,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _TicketStubTile(
                            asset: imgs.length > 2 ? imgs[2] : imgs[0],
                            label: 'MIDNIGHT 03',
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [t.primary, t.secondary],
                              ),
                              borderRadius: BorderRadius.circular(10),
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
                                  audio.isPlaying ? 'PARAR TREN' : 'SUBIR AL TREN',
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
                              borderRadius: BorderRadius.circular(10),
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
                                  audio.isCurrentQueueLocked ? 'FIJA' : 'RUTA',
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

class _TicketStubTile extends StatelessWidget {
  final String asset;
  final String label;
  final AppThemeTokens tokens;

  const _TicketStubTile({
    required this.asset,
    required this.label,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.78),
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

class ShinHaeinPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const ShinHaeinPlayerStage({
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
        child: Icon(Icons.train_rounded, size: 48, color: tokens.primary),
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
            child: _SubwayStreaksOverlay(
              isPlaying: audio.isPlaying,
              violetColor: t.primary,
              crimsonColor: t.secondary,
            ),
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.08,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: t.surfaceLow,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: t.primary.withValues(alpha: 0.75),
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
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
            const SizedBox(height: 14),
            Text(
              'NEXT STOP // LAST TRAIN INDIE',
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: t.secondary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.title ?? 'Sin estación activa',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 23,
                height: 1.08,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.artist ?? 'Shin Hae-In',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(
                fontSize: 12.5,
                color: t.textMuted,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _SubwayErrorBar(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// 6. KAORUKO WAGURI — Patisserie Ribbon Box + Sakura Blossom Petals
// =============================================================================

class _SakuraBlossomOverlay extends StatefulWidget {
  final bool isPlaying;
  final Color sakuraColor;
  final Color creamColor;

  const _SakuraBlossomOverlay({
    required this.isPlaying,
    required this.sakuraColor,
    required this.creamColor,
  });

  @override
  State<_SakuraBlossomOverlay> createState() => _SakuraBlossomOverlayState();
}

class _SakuraBlossomOverlayState extends State<_SakuraBlossomOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _SakuraBlossomOverlay oldWidget) {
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
          painter: _SakuraBlossomPainter(
            progress: _ctrl.value,
            sakuraColor: widget.sakuraColor,
            creamColor: widget.creamColor,
            active: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _SakuraBlossomPainter extends CustomPainter {
  final double progress;
  final Color sakuraColor;
  final Color creamColor;
  final bool active;

  const _SakuraBlossomPainter({
    required this.progress,
    required this.sakuraColor,
    required this.creamColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseAlpha = active ? 0.45 : 0.16;
    for (int i = 0; i < 14; i++) {
      final seed = (i * 0.713) % 1.0;
      final t = (progress + seed) % 1.0;
      final x = ((i * 0.31 + 0.06) % 0.88 + 0.06) * size.width +
          math.cos(t * 2 * math.pi + i) * 14.0;
      final y = t * (size.height + 20) - 10;
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final r = 4.2 + (i % 3) * 1.3;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * math.pi * 1.4 + i);
      final paint = Paint()
        ..color = (i % 3 == 0 ? creamColor : sakuraColor)
            .withValues(alpha: baseAlpha * fade);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: r, height: r * 1.5), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SakuraBlossomPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}

class WaguriHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const WaguriHomeHero({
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
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.secondary.withValues(alpha: 0.5), width: 1.4),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: [
            Positioned.fill(
              child: _SakuraBlossomOverlay(
                isPlaying: audio.isPlaying,
                sakuraColor: t.primary,
                creamColor: t.secondary,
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
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: t.primary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: t.secondary.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          '❀ PATISSERIE // KAORU HANA',
                          style: t.monoFont(TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: t.secondary,
                          )),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'SAKURA',
                        style: t.monoFont(TextStyle(
                          fontSize: 9.5,
                          color: t.primary,
                          letterSpacing: 1.1,
                        )),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Organic blob cameo + 2 ribbon cards
                  SizedBox(
                    height: 214,
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: ClipPath(
                            clipper: const BlobClipper(),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kaoruko Waguri',
                                        style: t.headingFont(TextStyle(
                                          fontSize: 23,
                                          height: 1.05,
                                          fontStyle: FontStyle.italic,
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
                                            color: t.secondary,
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
                                child: _PatisserieTile(
                                  asset: imgs.length > 1 ? imgs[1] : imgs[0],
                                  tag: 'CAKE II',
                                  tokens: t,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: _PatisserieTile(
                                  asset: imgs.length > 2 ? imgs[2] : imgs[0],
                                  tag: 'BLOOM III',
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.primary,
                              borderRadius: BorderRadius.circular(24),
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
                                  audio.isPlaying ? 'PAUSAR' : 'ESCUCHAR',
                                  style: t.bodyFont(const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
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
                          builder: (_, _, _) => Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: t.secondary.withValues(alpha: 0.55),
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
                                  audio.isCurrentQueueLocked ? 'FIJA' : 'JARDÍN',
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

class _PatisserieTile extends StatelessWidget {
  final String asset;
  final String tag;
  final AppThemeTokens tokens;

  const _PatisserieTile({
    required this.asset,
    required this.tag,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.secondary.withValues(alpha: 0.4)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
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
                tag,
                style: tokens.monoFont(TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.secondary,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WaguriPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const WaguriPlayerStage({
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
        child: Icon(Icons.cake_rounded, size: 48, color: tokens.primary),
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
            child: _SakuraBlossomOverlay(
              isPlaying: audio.isPlaying,
              sakuraColor: t.primary,
              creamColor: t.secondary,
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
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.surfaceLow,
                      border: Border.all(
                        color: t.secondary.withValues(alpha: 0.75),
                        width: 2.0,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: t.primary.withValues(alpha: 0.6),
                          width: 1.2,
                        ),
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
              '❀ KAORU HANA • PATISSERIE',
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                letterSpacing: 1.4,
                color: t.secondary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.title ?? 'Sin pista activa',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: t.headingFont(TextStyle(
                fontSize: 25,
                height: 1.08,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              )),
            ),
            const SizedBox(height: 4),
            Text(
              track?.artist ?? 'Kaoruko Waguri',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(
                fontSize: 12.5,
                color: t.textMuted,
              )),
            ),
            if (audio.lastError != null) ...[
              const SizedBox(height: 8),
              _SubwayErrorBar(tokens: t, audio: audio, track: track),
            ],
          ],
        ),
      ],
    );
  }
}

class _SubwayErrorBar extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _SubwayErrorBar({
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
