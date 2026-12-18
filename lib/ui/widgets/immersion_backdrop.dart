import 'dart:io';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';

/// Global immersion backdrop wrapping the entire app scaffold.
/// Supports Character banners, the user's custom Pinterest gallery, or the
/// current track cover with strong top/bottom contrast scrims.
class ImmersionBackdrop extends StatefulWidget {
  final AppThemeTokens tokens;
  final SettingsController settings;
  final AudioController audio;
  final bool preferTrackCover;
  final Widget child;

  const ImmersionBackdrop({
    super.key,
    required this.tokens,
    required this.settings,
    required this.audio,
    this.preferTrackCover = false,
    required this.child,
  });

  @override
  State<ImmersionBackdrop> createState() => _ImmersionBackdropState();
}

class _ImmersionBackdropState extends State<ImmersionBackdrop> {
  String _cachedKey = '';
  Widget? _cachedBg;

  Widget _buildCachedBackground(
    AppThemeTokens tokens,
    SettingsController settings,
    AudioController audio,
    bool preferTrackCover,
  ) {
    final mode = settings.backdropMode;
    if (mode == BackdropMode.dark || settings.backdropOpacity <= 0.01) {
      return ColoredBox(color: tokens.bg);
    }

    final track = audio.currentTrack;
    final trackId = track?.videoId ?? '';
    final coverUrl = track?.thumbnailUrl ?? '';
    final blur = settings.backdropBlur;
    final opacity = settings.backdropOpacity;
    final slotIdx = settings.bannerSlotIndex;
    final customCount = settings.customGalleryPathsFor(tokens.id).length;

    final key =
        '${tokens.id.name}|$preferTrackCover|$mode|$blur|$opacity|$slotIdx|$customCount|'
        '${preferTrackCover || mode == BackdropMode.cover || mode == BackdropMode.gallery ? "$trackId|$coverUrl" : ""}';

    if (_cachedBg != null && _cachedKey == key) {
      return _cachedBg!;
    }

    final assets = tokens.galleryAssets;
    final safeSlot = slotIdx.clamp(0, assets.isEmpty ? 0 : assets.length - 1);
    final characterAsset =
        assets.isNotEmpty ? assets[safeSlot] : (tokens.bannerAsset ?? '');
    final customPath =
        settings.customArtForTrack(track?.videoId, themeId: tokens.id);
    final decodeWidth = blur > 0.5 ? 220 : 720;

    Widget fallbackLayer() => characterAsset.isNotEmpty
        ? Image.asset(
            characterAsset,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.35),
            cacheWidth: decodeWidth,
          )
        : ColoredBox(color: tokens.bg);

    Widget imageLayer;
    if (preferTrackCover) {
      final resolved = settings.resolveThemeCover(tokens.id, track?.videoId);
      if (resolved != null &&
          resolved.isFile &&
          File(resolved.path).existsSync()) {
        imageLayer = Image.file(
          File(resolved.path),
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.25),
          cacheWidth: decodeWidth,
          errorBuilder: (_, _, _) => fallbackLayer(),
        );
      } else if (resolved != null && !resolved.isFile) {
        imageLayer = Image.asset(
          resolved.path,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.25),
          cacheWidth: decodeWidth,
          errorBuilder: (_, _, _) => fallbackLayer(),
        );
      } else if (coverUrl.isNotEmpty) {
        imageLayer = CachedNetworkImage(
          imageUrl: coverUrl,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.25),
          memCacheWidth: decodeWidth,
          placeholder: (_, _) => fallbackLayer(),
          errorWidget: (_, _, _) => fallbackLayer(),
        );
      } else {
        imageLayer = fallbackLayer();
      }
    } else if (mode == BackdropMode.gallery &&
        customPath != null &&
        File(customPath).existsSync()) {
      imageLayer = Image.file(
        File(customPath),
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.35),
        cacheWidth: decodeWidth,
        errorBuilder: (_, _, _) => fallbackLayer(),
      );
    } else if (mode == BackdropMode.cover && coverUrl.isNotEmpty) {
      imageLayer = CachedNetworkImage(
        imageUrl: coverUrl,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.3),
        memCacheWidth: decodeWidth,
        placeholder: (_, _) => fallbackLayer(),
        errorWidget: (_, _, _) => fallbackLayer(),
      );
    } else {
      imageLayer = fallbackLayer();
    }

    if (blur > 0.5) {
      imageLayer = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Transform.scale(scale: 1.08, child: imageLayer),
      );
    }

    final subtlePattern = switch (tokens.id) {
      AppThemeId.blackCat || AppThemeId.haimiya =>
        _FilmScanlinePainter(color: tokens.primary.withValues(alpha: 0.05)),
      _ => null,
    };

    _cachedKey = key;
    _cachedBg = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: tokens.bg),
          Opacity(
            opacity: opacity,
            child: imageLayer,
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.22, 0.56, 1.0],
                  colors: [
                    tokens.bg.withValues(alpha: 0.70),
                    tokens.bg.withValues(alpha: 0.34),
                    tokens.bg.withValues(alpha: 0.72),
                    tokens.bg.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
          ),
          if (subtlePattern != null)
            IgnorePointer(
              child: CustomPaint(painter: subtlePattern),
            ),
        ],
      ),
    );
    return _cachedBg!;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.settings, widget.audio]),
      child: widget.child,
      builder: (context, staticChild) {
        final bg = _buildCachedBackground(
          widget.tokens,
          widget.settings,
          widget.audio,
          widget.preferTrackCover,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            bg,
            staticChild ?? widget.child,
          ],
        );
      },
    );
  }
}

class _FilmScanlinePainter extends CustomPainter {
  final Color color;
  const _FilmScanlinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    for (double y = 0; y < size.height; y += 5) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant _FilmScanlinePainter oldDelegate) =>
      oldDelegate.color != color;
}
