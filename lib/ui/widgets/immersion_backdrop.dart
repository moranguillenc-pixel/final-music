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
class ImmersionBackdrop extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([settings, audio]),
      child: child,
      builder: (context, staticChild) {
        final content = staticChild ?? child;
        final mode = settings.backdropMode;
        if (mode == BackdropMode.dark || settings.backdropOpacity <= 0.01) {
          return Container(color: tokens.bg, child: content);
        }

        final assets = tokens.galleryAssets;
        final slotIdx = settings.bannerSlotIndex.clamp(0, assets.isEmpty ? 0 : assets.length - 1);
        final characterAsset = assets.isNotEmpty ? assets[slotIdx] : (tokens.bannerAsset ?? '');
        final track = audio.currentTrack;
        final coverUrl = track?.thumbnailUrl;
        final customPath =
            settings.customArtForTrack(track?.videoId, themeId: tokens.id);

        final blur = settings.backdropBlur;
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
          final resolved =
              settings.resolveThemeCover(tokens.id, track?.videoId);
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
          } else if (coverUrl != null && coverUrl.isNotEmpty) {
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
        } else if (mode == BackdropMode.cover && coverUrl != null && coverUrl.isNotEmpty) {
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

        // Halftone dots removed from Rogue/Spider-Man/Marin per user request.
        final subtlePattern = switch (tokens.id) {
          AppThemeId.blackCat || AppThemeId.haimiya =>
            _FilmScanlinePainter(color: tokens.primary.withValues(alpha: 0.05)),
          _ => null,
        };

        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: tokens.bg),
            RepaintBoundary(
              child: Opacity(
                opacity: settings.backdropOpacity,
                child: imageLayer,
              ),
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
                child: RepaintBoundary(
                  child: CustomPaint(painter: subtlePattern),
                ),
              ),
            content,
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
