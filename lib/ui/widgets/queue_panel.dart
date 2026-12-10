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

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: t.surfaceLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.queueTitle,
                  style: t.headingFont(TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                    letterSpacing: t.archetype == ThemeArchetype.tacticalHud ? 0.9 : 0,
                  )),
                ),
                Text(
                  '${upNext.length} en cola',
                  style: t.monoFont(TextStyle(fontSize: 11, color: t.textMuted)),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: t.border),
          Expanded(
            child: upNext.isEmpty
                ? Center(
                    child: Text(
                      'Cola vacía — elige una canción',
                      style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: upNext.length > 150 ? 150 : upNext.length,
                    onReorder: audio.reorderQueue,
                    itemBuilder: (context, i) {
                      final track = upNext[i];
                      final queueIdx = audio.currentIndex + 1 + i;

                      return ListTile(
                        key: ValueKey('${track.videoId}_$queueIdx'),
                        dense: true,
                        onTap: () => audio.playAt(queueIdx),
                        onLongPress: () => showTrackOptionsSheet(context, audio, track),
                        leading: ClipRRect(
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
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyFont(TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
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
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
