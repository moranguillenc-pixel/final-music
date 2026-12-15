import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';

/// Global immersion backdrop wrapping the entire app scaffold.
/// Uses the active character banner or current track cover with adjustable
/// opacity/blur and a strong contrast scrim so top pills and text always stay
/// legible (>= 4.5:1) even at 80% opacity and 0px blur.
class ImmersionBackdrop extends StatelessWidget {
  final AppThemeTokens tokens;
  final SettingsController settings;
  final AudioController audio;
  final Widget child;

  const ImmersionBackdrop({
    super.key,
    required this.tokens,
    required this.settings,
    required this.audio,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([settings, audio]),
      builder: (context, _) {
        final mode = settings.backdropMode;
        if (mode == BackdropMode.dark || settings.backdropOpacity <= 0.01) {
          return Container(color: tokens.bg, child: child);
        }

        final assets = tokens.galleryAssets;
        final slotIdx = settings.bannerSlotIndex.clamp(0, assets.isEmpty ? 0 : assets.length - 1);
        final characterAsset = assets.isNotEmpty ? assets[slotIdx] : (tokens.bannerAsset ?? '');
        final coverUrl = audio.currentTrack?.thumbnailUrl;

        Widget fallbackLayer() => characterAsset.isNotEmpty
            ? Image.asset(
                characterAsset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.35),
                cacheWidth: 720,
              )
            : ColoredBox(color: tokens.bg);

        Widget imageLayer;
        if (mode == BackdropMode.cover && coverUrl != null && coverUrl.isNotEmpty) {
          imageLayer = CachedNetworkImage(
            imageUrl: coverUrl,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.3),
            memCacheWidth: 720,
            placeholder: (_, _) => fallbackLayer(),
            errorWidget: (_, _, _) => fallbackLayer(),
          );
        } else {
          imageLayer = fallbackLayer();
        }

        final blur = settings.backdropBlur;
        if (blur > 0.5) {
          imageLayer = ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Transform.scale(scale: 1.08, child: imageLayer),
          );
        }

        final subtlePattern = _patternPainterFor(tokens);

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
            // High-contrast top/bottom vignette scrim (keeps pills & text crisp)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.22, 0.56, 1.0],
                    colors: [
                      tokens.bg.withValues(alpha: 0.72),
                      tokens.bg.withValues(alpha: 0.36),
                      tokens.bg.withValues(alpha: 0.74),
                      tokens.bg.withValues(alpha: 0.96),
                    ],
                  ),
                ),
              ),
            ),
            // Subtle character-specific overlay texture (NO mesh/grid for Batman)
            if (subtlePattern != null)
              IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: subtlePattern),
                ),
              ),
            child,
          ],
        );
      },
    );
  }

  CustomPainter? _patternPainterFor(AppThemeTokens t) {
    return switch (t.id) {
      AppThemeId.rogue || AppThemeId.spiderman || AppThemeId.marin =>
        _HalftoneDotPainter(color: t.secondary.withValues(alpha: 0.08)),
      AppThemeId.blackCat || AppThemeId.haimiya =>
        _FilmScanlinePainter(color: t.primary.withValues(alpha: 0.055)),
      _ => null,
    };
  }
}

class _HalftoneDotPainter extends CustomPainter {
  final Color color;
  const _HalftoneDotPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    const step = 18.0;
    for (double y = 9; y < size.height; y += step) {
      for (double x = 9; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.15, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HalftoneDotPainter oldDelegate) =>
      oldDelegate.color != color;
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
