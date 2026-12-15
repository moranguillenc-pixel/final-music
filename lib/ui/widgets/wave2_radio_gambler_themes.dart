import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';

// =============================================================================
// 3. FAR CRY SAGA — 104.5 FM Guerrilla Radio + Spinning Cassette Deck
// =============================================================================

class _CassetteReelSpinner extends StatefulWidget {
  final bool isPlaying;
  final Color reelColor;
  final Color hubColor;
  final double size;

  const _CassetteReelSpinner({
    required this.isPlaying,
    required this.reelColor,
    required this.hubColor,
    this.size = 38,
  });

  @override
  State<_CassetteReelSpinner> createState() => _CassetteReelSpinnerState();
}

class _CassetteReelSpinnerState extends State<_CassetteReelSpinner>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _CassetteReelSpinner oldWidget) {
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
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => CustomPaint(
            painter: _CassetteReelPainter(
              angle: _ctrl.value * 2 * math.pi,
              reelColor: widget.reelColor,
              hubColor: widget.hubColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _CassetteReelPainter extends CustomPainter {
  final double angle;
  final Color reelColor;
  final Color hubColor;

  const _CassetteReelPainter({
    required this.angle,
    required this.reelColor,
    required this.hubColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;

    // Outer tape spool
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = reelColor.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = reelColor
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );

    // 3 rotating hub spokes
    final spokePaint = Paint()
      ..color = hubColor
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final a = angle + i * (2 * math.pi / 3);
      final p1 = Offset(
        center.dx + math.cos(a) * (r * 0.26),
        center.dy + math.sin(a) * (r * 0.26),
      );
      final p2 = Offset(
        center.dx + math.cos(a) * (r * 0.78),
        center.dy + math.sin(a) * (r * 0.78),
      );
      canvas.drawLine(p1, p2, spokePaint);
    }

    // Center hole
    canvas.drawCircle(
      center,
      r * 0.25,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      r * 0.25,
      Paint()
        ..color = hubColor
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _CassetteReelPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

class FarCryHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const FarCryHomeHero({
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

    return ClipPath(
      clipper: const TornEdgeClipper(notch: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
        decoration: BoxDecoration(
          color: t.surfaceLow,
          border: Border.all(color: t.border, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // FM Radio Broadcast bar
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: audio.isPlaying ? t.secondary : t.surfaceHigh,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: audio.isPlaying ? Colors.white : t.textMuted,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        audio.isPlaying ? 'ON AIR' : 'STANDBY',
                        style: t.monoFont(const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 1.0,
                        )),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '104.5 FM • ROOK · HOPE · YARA',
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
                _CassetteReelSpinner(
                  isPlaying: audio.isPlaying,
                  reelColor: t.primary,
                  hubColor: t.secondary,
                  size: 24,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Guerrilla Postcard Banner
            SizedBox(
              height: 172,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      imgs[0],
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.35),
                      cacheWidth: 640,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            t.bg.withValues(alpha: 0.25),
                            t.bg.withValues(alpha: 0.9),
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
                            'FAR CRY RADIO',
                            style: t.headingFont(TextStyle(
                              fontSize: 28,
                              height: 1.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              color: t.primary,
                            )),
                          ),
                          if (track != null)
                            Text(
                              'TRANSMITIENDO: ${track.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.monoFont(TextStyle(
                                fontSize: 10,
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

            // Two stamped region postcards
            SizedBox(
              height: 108,
              child: Row(
                children: [
                  Expanded(
                    child: _PostcardTile(
                      asset: imgs.length > 1 ? imgs[1] : imgs[0],
                      stamp: 'HOPE COUNTY // FC5',
                      tokens: t,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PostcardTile(
                      asset: imgs.length > 2 ? imgs[2] : imgs[0],
                      stamp: 'YARA LIBRE // FC6',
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
                        borderRadius: BorderRadius.circular(4),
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
                            audio.isPlaying ? 'PAUSAR RADIO' : 'SINTONIZAR',
                            style: t.headingFont(const TextStyle(
                              fontSize: 14,
                              letterSpacing: 1.2,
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
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: t.secondary, width: 1.3),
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
                            audio.isCurrentQueueLocked ? 'FIJA' : 'ALEATORIO',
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
    );
  }
}

class _PostcardTile extends StatelessWidget {
  final String asset;
  final String stamp;
  final AppThemeTokens tokens;

  const _PostcardTile({
    required this.asset,
    required this.stamp,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tokens.border, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.4),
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
                stamp,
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

class FarCryPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const FarCryPlayerStage({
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
        child: Icon(Icons.radio_rounded, size: 48, color: tokens.primary),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cassette Deck Shell
        Flexible(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.surfaceLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.primary.withValues(alpha: 0.6), width: 1.5),
            ),
            child: Column(
              children: [
                // Top cassette label strip
                Row(
                  children: [
                    Text(
                      'SIDE A • C-90',
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: t.primary,
                      )),
                    ),
                    const Spacer(),
                    Text(
                      audio.isPlaying ? '● REC / PLAY' : '■ STOP',
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: audio.isPlaying ? t.secondary : t.textMuted,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Cover window + twin spinning reels
                Expanded(
                  child: Row(
                    children: [
                      _CassetteReelSpinner(
                        isPlaying: audio.isPlaying,
                        reelColor: t.primary,
                        hubColor: t.secondary,
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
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
                      const SizedBox(width: 10),
                      _CassetteReelSpinner(
                        isPlaying: audio.isPlaying,
                        reelColor: t.primary,
                        hubColor: t.secondary,
                        size: 40,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Analog FM Dial Scale
                Container(
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: t.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('88', style: t.monoFont(TextStyle(fontSize: 9, color: t.textMuted))),
                      Text('96', style: t.monoFont(TextStyle(fontSize: 9, color: t.textMuted))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        color: t.secondary,
                        child: Text(
                          '104.5 FM',
                          style: t.monoFont(const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          )),
                        ),
                      ),
                      Text('108', style: t.monoFont(TextStyle(fontSize: 9, color: t.textMuted))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          track?.title ?? 'Sin transmisión',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            height: 1.05,
            letterSpacing: 0.8,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.artist ?? 'FAR CRY RADIO').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            color: t.primary,
            letterSpacing: 1.1,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _Wave2ErrorBar(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

// =============================================================================
// 4. NICK L4D2 — Safe Room Door + Gambler's Playing Card Deck
// =============================================================================

class _SafeRoomBeaconBar extends StatefulWidget {
  final bool isPlaying;
  final Color beaconColor;

  const _SafeRoomBeaconBar({
    required this.isPlaying,
    required this.beaconColor,
  });

  @override
  State<_SafeRoomBeaconBar> createState() => _SafeRoomBeaconBarState();
}

class _SafeRoomBeaconBarState extends State<_SafeRoomBeaconBar>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctrl;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _SafeRoomBeaconBar oldWidget) {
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
        builder: (_, __) {
          final alpha = widget.isPlaying ? 0.35 + _ctrl.value * 0.65 : 0.28;
          return Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.beaconColor.withValues(alpha: alpha),
              boxShadow: widget.isPlaying
                  ? [
                      BoxShadow(
                        color: widget.beaconColor.withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ]
                  : null,
            ),
          );
        },
      ),
    );
  }
}

class NickHomeHero extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final VoidCallback onPlayToggle;
  final VoidCallback onShuffle;

  const NickHomeHero({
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

    return ClipPath(
      clipper: const TornEdgeClipper(notch: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
        decoration: BoxDecoration(
          color: t.surfaceLow,
          border: Border.all(color: t.border, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Safe Room Header + Card Suits
            Row(
              children: [
                _SafeRoomBeaconBar(
                  isPlaying: audio.isPlaying,
                  beaconColor: t.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SAFE ROOM // NO MERCY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: t.secondary,
                      letterSpacing: 1.2,
                    )),
                  ),
                ),
                Text(
                  '♠ ♥ ♣ ♦',
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 2,
                    color: t.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Gambler's split: Ace portrait + 2 cards
            SizedBox(
              height: 210,
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: t.secondary.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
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
                                    t.bg.withValues(alpha: 0.88),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                color: Colors.white,
                                child: Text(
                                  'A♠',
                                  style: t.monoFont(const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black,
                                  )),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 10,
                              right: 10,
                              bottom: 10,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'NICK • GAMBLER',
                                    style: t.headingFont(TextStyle(
                                      fontSize: 22,
                                      height: 1.0,
                                      letterSpacing: 1.0,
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
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Column(
                      children: [
                        Expanded(
                          child: _GamblerCardTile(
                            asset: imgs.length > 1 ? imgs[1] : imgs[0],
                            pip: 'K♥',
                            tokens: t,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _GamblerCardTile(
                            asset: imgs.length > 2 ? imgs[2] : imgs[0],
                            pip: 'J♦',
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
                        borderRadius: BorderRadius.circular(4),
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
                            audio.isPlaying ? 'CERRAR PUERTA' : 'ALL IN • PLAY',
                            style: t.headingFont(const TextStyle(
                              fontSize: 14,
                              letterSpacing: 1.2,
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
                    builder: (_, __, ___) => Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: t.secondary.withValues(alpha: 0.7),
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
                            audio.isCurrentQueueLocked ? 'FIJA' : 'BARAJAR',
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
    );
  }
}

class _GamblerCardTile extends StatelessWidget {
  final String asset;
  final String pip;
  final AppThemeTokens tokens;

  const _GamblerCardTile({
    required this.asset,
    required this.pip,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: tokens.border, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.45),
              cacheWidth: 420,
            ),
            Positioned(
              top: 5,
              right: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                color: Colors.black.withValues(alpha: 0.75),
                child: Text(
                  pip,
                  style: tokens.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: tokens.primary,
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

class NickPlayerStage extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final bool enableHero;

  const NickPlayerStage({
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
        child: Icon(Icons.casino_rounded, size: 50, color: tokens.primary),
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
        // Ace Playing Card Frame
        Flexible(
          child: Center(
            child: AspectRatio(
              aspectRatio: 0.86,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.surfaceLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: t.secondary.withValues(alpha: 0.8),
                    width: 2,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'A♠',
                          style: t.monoFont(TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: t.secondary,
                          )),
                        ),
                        Row(
                          children: [
                            _SafeRoomBeaconBar(
                              isPlaying: audio.isPlaying,
                              beaconColor: t.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              audio.lastError != null
                                  ? 'HORDE ALERT'
                                  : 'SAFE ROOM',
                              style: t.monoFont(TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: t.primary,
                              )),
                            ),
                          ],
                        ),
                        Text(
                          'A♥',
                          style: t.monoFont(TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: t.primary,
                          )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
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
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          track?.title ?? 'Sin pista en Safe Room',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.headingFont(TextStyle(
            fontSize: 23,
            height: 1.05,
            letterSpacing: 0.8,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          (track?.artist ?? 'LEFT 4 DEAD 2').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            color: t.primary,
            letterSpacing: 1.2,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          _Wave2ErrorBar(tokens: t, audio: audio, track: track),
        ],
      ],
    );
  }
}

class _Wave2ErrorBar extends StatelessWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;

  const _Wave2ErrorBar({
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
