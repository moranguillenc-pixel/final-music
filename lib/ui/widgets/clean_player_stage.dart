import 'dart:io';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';

/// Clean box-free Now Playing centerpiece inspired by Apple Music / Tidal.
/// Automatically prefers the user's custom Pinterest gallery photo for the
/// current track (when enabled and populated), with soft primary glow halo.
class CleanPlayerStage extends StatefulWidget {
  final AppThemeTokens tokens;
  final AudioController audio;
  final TrackItem? track;
  final PlayerFrameMode frameMode;
  final bool enableHero;
  final bool compactLandscape;

  const CleanPlayerStage({
    super.key,
    required this.tokens,
    required this.audio,
    required this.track,
    required this.frameMode,
    this.enableHero = false,
    this.compactLandscape = false,
  });

  @override
  State<CleanPlayerStage> createState() => _CleanPlayerStageState();
}

class _CleanPlayerStageState extends State<CleanPlayerStage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _vinylCtrl;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vinylCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncVinyl();
  }

  @override
  void didUpdateWidget(covariant CleanPlayerStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio.isPlaying != widget.audio.isPlaying ||
        oldWidget.frameMode != widget.frameMode) {
      _syncVinyl();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    _syncVinyl();
  }

  void _syncVinyl() {
    if (!mounted) return;
    final shouldRun = widget.frameMode == PlayerFrameMode.vinyl &&
        widget.audio.isPlaying &&
        _inForeground &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (shouldRun && !_vinylCtrl.isAnimating) {
      _vinylCtrl.repeat();
    } else if (!shouldRun && _vinylCtrl.isAnimating) {
      _vinylCtrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vinylCtrl.dispose();
    super.dispose();
  }

  Widget _artImage({BoxFit fit = BoxFit.cover}) {
    final track = widget.track;
    final t = widget.tokens;
    final settings = widget.audio.settings;
    final resolved = settings.resolveThemeCover(t.id, track?.videoId);

    Widget raw;
    if (resolved != null &&
        resolved.isFile &&
        File(resolved.path).existsSync()) {
      raw = Image.file(
        File(resolved.path),
        fit: fit,
        alignment: const Alignment(0, -0.35),
        cacheWidth: 640,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => Container(
          color: t.surface,
          alignment: Alignment.center,
          child: Icon(Icons.music_note_rounded, size: 52, color: t.textMuted),
        ),
      );
    } else if (resolved != null && !resolved.isFile) {
      raw = Image.asset(
        resolved.path,
        fit: fit,
        alignment: const Alignment(0, -0.35),
        cacheWidth: 640,
        width: double.infinity,
        height: double.infinity,
      );
    } else if (track == null || track.thumbnailUrl.isEmpty) {
      raw = Container(
        color: t.surface,
        alignment: Alignment.center,
        child: Icon(Icons.music_note_rounded, size: 58, color: t.textMuted),
      );
    } else {
      raw = CachedNetworkImage(
        imageUrl: track.thumbnailUrl,
        memCacheWidth: 720,
        fit: fit,
        alignment: const Alignment(0, -0.35),
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, _) => Container(color: t.surface),
        errorWidget: (_, _, _) => Container(
          color: t.surface,
          alignment: Alignment.center,
          child: Icon(Icons.music_note_rounded, size: 52, color: t.textMuted),
        ),
      );
    }
    return (widget.enableHero && track != null)
        ? Hero(tag: 'cover_${track.videoId}', child: raw)
        : raw;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final track = widget.track;
    final audio = widget.audio;

    Widget artwork;
    if (widget.frameMode == PlayerFrameMode.vinyl) {
      artwork = AspectRatio(
        aspectRatio: 1,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _vinylCtrl,
            builder: (_, child) => Transform.rotate(
              angle: _vinylCtrl.value * 2 * math.pi,
              child: child,
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Colors.black,
                    Color(0xFF18181B),
                    Colors.black,
                    Color(0xFF222226),
                    Colors.black,
                  ],
                  stops: [0.0, 0.45, 0.50, 0.80, 1.0],
                ),
                border: Border.all(
                  color: t.primary.withValues(alpha: 0.48),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: t.primary.withValues(alpha: 0.22),
                    blurRadius: 34,
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.65),
                    blurRadius: 34,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ClipOval(child: _artImage()),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: t.bg,
                      border: Border.all(
                        color: t.primary.withValues(alpha: 0.8),
                        width: 2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      final ratio = widget.frameMode == PlayerFrameMode.portrait4x5 ? (4 / 5) : 1.0;
      artwork = AspectRatio(
        aspectRatio: ratio,
        child: AnimatedScale(
          scale: audio.isPlaying ? 1.0 : 0.94,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                // Subtle primary color ambient halo behind the 4:5 cover
                BoxShadow(
                  color: t.primary.withValues(alpha: audio.isPlaying ? 0.28 : 0.14),
                  blurRadius: 40,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.62),
                  blurRadius: 34,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _artImage(),
                  if (audio.isBuffering)
                    Container(
                      color: Colors.black.withValues(alpha: 0.45),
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
      );
    }

    final swipeArtwork = Center(
      child: GestureDetector(
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -250) {
            audio.next();
          } else if (v > 250) {
            audio.previous();
          }
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: widget.compactLandscape ? 4 : 10,
          ),
          child: artwork,
        ),
      ),
    );

    if (widget.compactLandscape) {
      return swipeArtwork;
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: swipeArtwork),
        const SizedBox(height: 18),
        Text(
          track?.title ?? 'Sin pista activa',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.left,
          style: t.headingFont(TextStyle(
            fontSize: 25,
            height: 1.06,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          )),
        ),
        const SizedBox(height: 4),
        Text(
          track?.displayArtist ?? 'Elige una canción',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodyFont(TextStyle(
            fontSize: 13.5,
            color: t.textMuted,
          )),
        ),
        if (audio.lastError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    audio.lastError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.monoFont(const TextStyle(
                      fontSize: 10,
                      color: Color(0xFFFFB4B4),
                    )),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    if (audio.currentIndex >= 0) {
                      audio.playAt(audio.currentIndex);
                    }
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: t.primary,
                    minimumSize: const Size(48, 36),
                  ),
                  child: const Text('REINTENTAR'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
