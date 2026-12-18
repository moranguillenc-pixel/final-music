import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'track_options_sheet.dart';

/// Curved rounded-squares queue browser (inspired by Reverie's curved arc list).
/// Displays the current track + upNext tracks along a smooth horizontal parabola,
/// spotlighting the center-focused track with a glowing theme ring.
class CurvedQueueView extends StatefulWidget {
  final AudioController audio;
  final AppThemeTokens tokens;
  final List<TrackItem> upNext;

  const CurvedQueueView({
    super.key,
    required this.audio,
    required this.tokens,
    required this.upNext,
  });

  @override
  State<CurvedQueueView> createState() => _CurvedQueueViewState();
}

class _CurvedQueueViewState extends State<CurvedQueueView> {
  static const double _itemExtent = 84.0;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _fmtDur(int seconds) {
    if (seconds <= 0) return '';
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildSquareCover(
    AppThemeTokens t,
    TrackItem track, {
    required bool isFocused,
    required bool isPlayingNow,
  }) {
    final resolved =
        widget.audio.settings.resolveThemeCover(t.id, track.videoId);

    Widget img;
    if (resolved != null &&
        resolved.isFile &&
        File(resolved.path).existsSync()) {
      img = Image.file(
        File(resolved.path),
        width: 54,
        height: 54,
        cacheWidth: 140,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
      );
    } else if (resolved != null && !resolved.isFile) {
      img = Image.asset(
        resolved.path,
        width: 54,
        height: 54,
        cacheWidth: 140,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
      );
    } else if (track.thumbnailUrl.isNotEmpty) {
      img = CachedNetworkImage(
        imageUrl: track.thumbnailUrl,
        width: 54,
        height: 54,
        memCacheWidth: 140,
        fit: BoxFit.cover,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
      );
    } else {
      img = Container(
        width: 54,
        height: 54,
        color: t.surfaceHigh,
        child: Icon(Icons.music_note_rounded, color: t.primary, size: 22),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 56,
      height: 56,
      padding: EdgeInsets.all(isPlayingNow || isFocused ? 2.0 : 0.8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isPlayingNow
              ? t.primary
              : (isFocused
                  ? t.primary.withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.14)),
          width: isPlayingNow ? 2.0 : (isFocused ? 1.5 : 1.0),
        ),
        boxShadow: isPlayingNow || isFocused
            ? [
                BoxShadow(
                  color: t.primary.withValues(alpha: isPlayingNow ? 0.34 : 0.18),
                  blurRadius: 14,
                  spreadRadius: -2,
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.5),
        child: img,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final audio = widget.audio;
    final current = audio.currentTrack;

    // Build combined list: [currentTrack (if any), ...upNext (capped at 180)]
    final cappedUpNext = widget.upNext.length > 180
        ? widget.upNext.sublist(0, 180)
        : widget.upNext;
    final items = <({TrackItem track, int queueIdx, bool isCurrent})>[
      if (current != null)
        (track: current, queueIdx: audio.currentIndex, isCurrent: true),
      for (var i = 0; i < cappedUpNext.length; i++)
        (
          track: cappedUpNext[i],
          queueIdx: audio.currentIndex + 1 + i,
          isCurrent: false,
        ),
    ];

    if (items.isEmpty) {
      return Center(
        child: Text(
          'Cola vacía — elige una canción',
          style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportH = constraints.maxHeight.clamp(240.0, 1200.0);
        final topPad = (viewportH * 0.24).clamp(40.0, 160.0);
        final bottomPad = (viewportH * 0.34).clamp(90.0, 220.0);
        final focalY = viewportH * 0.40;

        return AnimatedBuilder(
          animation: _scrollCtrl,
          builder: (context, _) {
            final scrollOffset =
                _scrollCtrl.hasClients ? _scrollCtrl.offset : 0.0;

            return ListView.builder(
              controller: _scrollCtrl,
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
              itemExtent: _itemExtent,
              itemCount: items.length,
              itemBuilder: (context, i) {
                final entry = items[i];
                final track = entry.track;
                final itemCenterY =
                    topPad + (i * _itemExtent) + (_itemExtent / 2) - scrollOffset;
                final normalized =
                    ((itemCenterY - focalY) / (viewportH * 0.44)).clamp(-1.35, 1.35);
                final absDist = normalized.abs();

                // Smooth parabola: closest to focalY sits left (x=18), sweeps right above/below
                final curveX = 18.0 + (normalized * normalized) * 96.0;
                final opacity = (1.0 - absDist * 0.56).clamp(0.30, 1.0);
                final scale = (1.03 - absDist * 0.13).clamp(0.86, 1.03);
                final isFocused = absDist < 0.22;

                final durStr = _fmtDur(track.durationSeconds);
                final subtitle = durStr.isNotEmpty
                    ? '${track.displayArtist} • $durStr'
                    : track.displayArtist;

                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: curveX, right: 16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          audio.playAt(entry.queueIdx);
                        },
                        onLongPress: () =>
                            showTrackOptionsSheet(context, audio, track),
                        child: Row(
                          children: [
                            _buildSquareCover(
                              t,
                              track,
                              isFocused: isFocused,
                              isPlayingNow: entry.isCurrent,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (entry.isCurrent)
                                    Text(
                                      'SONANDO AHORA',
                                      style: t.monoFont(TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        color: t.primary,
                                      )),
                                    ),
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.headingFont(TextStyle(
                                      fontSize: entry.isCurrent || isFocused
                                          ? 15.0
                                          : 13.8,
                                      fontWeight: FontWeight.w700,
                                      color: entry.isCurrent
                                          ? t.primary
                                          : t.textPrimary,
                                    )),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.bodyFont(TextStyle(
                                      fontSize: 11.5,
                                      color: t.textMuted,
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
                );
              },
            );
          },
        );
      },
    );
  }
}
