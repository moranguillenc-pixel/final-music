import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'track_options_sheet.dart';

class QueuePanel extends StatelessWidget {
  final AudioController audio;

  const QueuePanel({super.key, required this.audio});

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final upNext = audio.upNext;
    final isBatman = t.id == AppThemeId.batman;
    final isSpider = t.id == AppThemeId.spiderman;
    final isRogue = t.id == AppThemeId.rogue;
    final isStitch = isBatman || isSpider || isRogue;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: t.surfaceLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: isStitch
                ? const EdgeInsets.fromLTRB(14, 12, 14, 10)
                : EdgeInsets.zero,
            padding: isStitch
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                : const EdgeInsets.fromLTRB(16, 16, 16, 10),
            decoration: isStitch
                ? BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(t.cardRadius),
                    border: Border.all(
                      color: t.border,
                      width: (isSpider || isRogue) ? 1.8 : 1.0,
                    ),
                    boxShadow: (isSpider || isRogue)
                        ? [
                            BoxShadow(
                              color: isSpider ? t.secondary : t.primary,
                              offset: const Offset(3, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  )
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.queueTitle,
                  style: t.headingFont(TextStyle(
                    fontSize: isStitch ? 20 : 16,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                    letterSpacing: isBatman || isRogue ? 1.0 : 0,
                  )),
                ),
                Container(
                  padding: isStitch
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                      : EdgeInsets.zero,
                  decoration: isStitch
                      ? BoxDecoration(
                          color: t.surfaceHigh,
                          borderRadius: BorderRadius.circular(t.cardRadius),
                          border: Border.all(color: t.border.withValues(alpha: 0.7)),
                        )
                      : null,
                  child: Text(
                    '${upNext.length} en cola',
                    style: t.monoFont(TextStyle(
                      fontSize: 11,
                      fontWeight: isStitch ? FontWeight.w700 : FontWeight.w400,
                      color: isStitch ? t.secondary : t.textMuted,
                    )),
                  ),
                ),
              ],
            ),
          ),
          if (!isStitch) Divider(height: 1, color: t.border),
          Expanded(
            child: upNext.isEmpty
                ? Center(
                    child: Text(
                      'Cola vacía — elige una canción',
                      style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
                    ),
                  )
                : ReorderableListView.builder(
                    padding: isStitch
                        ? const EdgeInsets.fromLTRB(14, 2, 14, 12)
                        : EdgeInsets.zero,
                    buildDefaultDragHandles: false,
                    itemCount: upNext.length > 150 ? 150 : upNext.length,
                    onReorder: audio.reorderQueue,
                    itemBuilder: (context, i) {
                      final track = upNext[i];
                      final queueIdx = audio.currentIndex + 1 + i;

                      final tile = ListTile(
                        dense: true,
                        contentPadding: isStitch
                            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
                            : null,
                        onTap: () => audio.playAt(queueIdx),
                        onLongPress: () => showTrackOptionsSheet(context, audio, track),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isStitch) ...[
                              SizedBox(
                                width: 22,
                                child: Text(
                                  '${i + 1}'.padLeft(2, '0'),
                                  style: t.monoFont(TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: i == 0 ? t.primary : t.secondary,
                                  )),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            ClipRRect(
                              borderRadius: BorderRadius.circular(t.cardRadius * 0.5),
                              child: CachedNetworkImage(
                                imageUrl: track.thumbnailUrl,
                                width: 38,
                                height: 38,
                                memCacheWidth: 96,
                                memCacheHeight: 96,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyFont(TextStyle(
                            fontSize: 12.5,
                            fontWeight: isStitch ? FontWeight.w600 : FontWeight.w500,
                            color: t.textPrimary,
                          )),
                        ),
                        subtitle: Text(
                          track.displayArtist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyFont(TextStyle(fontSize: 11, color: t.textMuted)),
                        ),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          child: Icon(Icons.drag_handle_rounded, size: 18, color: t.textMuted),
                        ),
                      );

                      if (!isStitch) {
                        return KeyedSubtree(
                          key: ValueKey('${track.videoId}_$queueIdx'),
                          child: tile,
                        );
                      }

                      return Container(
                        key: ValueKey('${track.videoId}_$queueIdx'),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(t.cardRadius),
                          border: Border.all(
                            color: i == 0 ? t.primary : t.border.withValues(alpha: 0.75),
                            width: (isSpider || isRogue) ? 1.4 : 1.0,
                          ),
                          boxShadow: (isSpider || isRogue)
                              ? [
                                  BoxShadow(
                                    color: (i == 0 ? t.primary : t.secondary)
                                        .withValues(alpha: 0.85),
                                    offset: const Offset(2.5, 2.5),
                                    blurRadius: 0,
                                  ),
                                ]
                              : null,
                        ),
                        child: tile,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
