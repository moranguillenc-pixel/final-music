import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'curved_queue_view.dart';
import 'theme_decorations.dart';
import 'track_options_sheet.dart';

class QueuePanel extends StatefulWidget {
  final AudioController audio;

  const QueuePanel({super.key, required this.audio});

  @override
  State<QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends State<QueuePanel> {
  bool _curvedMode = true;

  AudioController get audio => widget.audio;

  String _indexLabel(AppThemeId id, int i) => switch (id) {
        AppThemeId.rainbowSix => 'OP-${(i + 1).toString().padLeft(2, '0')}',
        AppThemeId.farCry5 => 'A${i + 1}',
        AppThemeId.spiderman => '#${i + 1}',
        AppThemeId.rogue => 'X-${(i + 1).toString().padLeft(2, '0')}',
        _ => (i + 1).toString().padLeft(2, '0'),
      };

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final upNext = audio.upNext;
    final isComic = t.id == AppThemeId.spiderman || t.id == AppThemeId.rogue;
    final isEditorial = t.id == AppThemeId.blackCat ||
        t.id == AppThemeId.floresMarchitas ||
        t.id == AppThemeId.adaWong ||
        t.id == AppThemeId.wonderWoman;
    final isR6 = t.id == AppThemeId.rainbowSix;
    final isFarCry = t.id == AppThemeId.farCry5;
    final isGoku = t.id == AppThemeId.goku;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: _curvedMode ? Colors.transparent : t.surfaceLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: isEditorial
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(14, 12, 14, 10),
            padding: isEditorial
                ? const EdgeInsets.fromLTRB(18, 16, 18, 12)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: isEditorial
                ? BoxDecoration(
                    border: Border(bottom: BorderSide(color: t.border)),
                  )
                : BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(t.cardRadius),
                    border: isR6
                        ? Border(left: BorderSide(color: t.primary, width: 3.5))
                        : Border.all(
                            color: isComic ? Colors.black : t.border,
                            width: isComic ? 2 : 1.0,
                          ),
                    boxShadow: isComic
                        ? [
                            BoxShadow(
                              color: t.id == AppThemeId.spiderman
                                  ? t.secondary
                                  : t.primary,
                              offset: const Offset(3, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isFarCry ? '${t.queueTitle} • SIDE A' : t.queueTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.headingFont(TextStyle(
                          fontSize: isEditorial ? 22 : 19,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                          letterSpacing: isR6 || isComic ? 0.9 : 0,
                        )),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: t.surfaceHigh,
                        borderRadius: BorderRadius.circular(t.cardRadius),
                        border:
                            Border.all(color: t.border.withValues(alpha: 0.7)),
                      ),
                      child: Text(
                        '${upNext.length} en cola',
                        style: t.monoFont(TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: t.secondary,
                        )),
                      ),
                    ),
                  ],
                ),
                if (upNext.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Builder(builder: (_) {
                    final totalSec = upNext.fold<int>(
                      0,
                      (sum, tr) => sum + tr.durationSeconds,
                    );
                    final mins = (totalSec / 60).round();
                    final sub = mins > 0
                        ? '${upNext.length} pistas • ~$mins min restantes'
                        : '${upNext.length} pistas en cola';
                    return Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.monoFont(TextStyle(
                        fontSize: 10,
                        color: t.textMuted,
                      )),
                    );
                  }),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _curvedMode = !_curvedMode),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _curvedMode
                              ? t.primary.withValues(alpha: 0.2)
                              : t.surfaceHigh,
                          borderRadius: BorderRadius.circular(t.cardRadius),
                          border: Border.all(
                            color: _curvedMode
                                ? t.primary
                                : t.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Text(
                          _curvedMode ? '✦ Curva' : '≡ Lista',
                          style: t.monoFont(TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _curvedMode ? t.primary : t.textPrimary,
                          )),
                        ),
                      ),
                    ),
                    if (audio.isPlayingYoQueue)
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _toggleQueueLock(context, t),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: audio.isCurrentQueueLocked
                                ? t.primary.withValues(alpha: 0.2)
                                : t.surfaceHigh,
                            borderRadius: BorderRadius.circular(t.cardRadius),
                            border: Border.all(
                              color: audio.isCurrentQueueLocked
                                  ? t.primary
                                  : t.border.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                audio.isCurrentQueueLocked
                                    ? Icons.lock_rounded
                                    : Icons.lock_open_rounded,
                                size: 13,
                                color: audio.isCurrentQueueLocked
                                    ? t.primary
                                    : t.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                audio.isCurrentQueueLocked ? 'Fija' : 'Libre',
                                style: t.monoFont(TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: audio.isCurrentQueueLocked
                                      ? t.primary
                                      : t.textMuted,
                                )),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (audio.hasFrozenYoCheckpoint)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: t.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(t.cardRadius),
                border: Border.all(color: t.primary.withValues(alpha: 0.65)),
              ),
              child: Row(
                children: [
                  Icon(Icons.bookmark_rounded, size: 18, color: t.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tu cola de "Yo" está guardada',
                          style: t.bodyFont(TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          )),
                        ),
                        Text(
                          'Faltan ${audio.frozenYoRemainingCount} canciones donde quedaste',
                          style: t.monoFont(TextStyle(
                            fontSize: 10,
                            color: t.textMuted,
                          )),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.bg,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => audio.resumeYoQueue(),
                    child: const Text('Reanudar', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _curvedMode
                ? CurvedQueueView(
                    audio: audio,
                    tokens: t,
                    upNext: upNext,
                  )
                : upNext.isEmpty
                    ? Center(
                        child: Text(
                          'Cola vacía — elige una canción',
                          style: t.bodyFont(
                            TextStyle(color: t.textMuted, fontSize: 13),
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                    padding: isEditorial
                        ? const EdgeInsets.fromLTRB(16, 4, 16, 16)
                        : const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    buildDefaultDragHandles: false,
                    itemCount: upNext.length > 150 ? 150 : upNext.length,
                    onReorder: audio.reorderQueue,
                    itemBuilder: (context, i) {
                      final track = upNext[i];
                      final queueIdx = audio.currentIndex + 1 + i;

                      final tile = ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: isEditorial ? 4 : 10,
                          vertical: 2,
                        ),
                        onTap: () => audio.playAt(queueIdx),
                        onLongPress: () => showTrackOptionsSheet(context, audio, track),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: isR6 || t.id == AppThemeId.rogue ? 36 : 24,
                              child: Text(
                                _indexLabel(t.id, i),
                                style: t.monoFont(TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: i == 0 ? t.primary : t.secondary,
                                )),
                              ),
                            ),
                            const SizedBox(width: 4),
                            wrapThemeShape(
                              t,
                              cut: 7,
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
                          style: (isEditorial ? t.headingFont : t.bodyFont)(TextStyle(
                            fontSize: isEditorial ? 14 : 12.5,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          )),
                        ),
                        subtitle: Text(
                          track.displayArtist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: (isFarCry ? t.monoFont : t.bodyFont)(TextStyle(
                            fontSize: 11,
                            color: t.textMuted,
                          )),
                        ),
                        trailing: audio.isCurrentQueueLocked
                            ? Icon(
                                Icons.lock_outline_rounded,
                                size: 16,
                                color: t.textMuted.withValues(alpha: 0.55),
                              )
                            : ReorderableDragStartListener(
                                index: i,
                                child: Icon(
                                  Icons.drag_handle_rounded,
                                  size: 18,
                                  color: t.textMuted,
                                ),
                              ),
                      );

                      if (isEditorial) {
                        return Container(
                          key: ValueKey('${track.videoId}_$queueIdx'),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: t.border.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                          child: tile,
                        );
                      }

                      Widget card = Container(
                        key: ValueKey('${track.videoId}_$queueIdx'),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(t.cardRadius),
                          border: isR6 || isGoku
                              ? Border(
                                  left: BorderSide(
                                    color: i == 0 ? t.primary : t.border,
                                    width: i == 0 ? 3.5 : 1.5,
                                  ),
                                )
                              : Border.all(
                                  color: isComic
                                      ? Colors.black
                                      : (i == 0
                                          ? t.primary
                                          : t.border.withValues(alpha: 0.75)),
                                  width: isComic ? 1.8 : 1.0,
                                ),
                          boxShadow: isComic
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

                      if (t.id == AppThemeId.spiderman && i < 6) {
                        card = Transform.rotate(
                          key: ValueKey('${track.videoId}_$queueIdx'),
                          angle: i.isEven ? -0.008 : 0.008,
                          child: card,
                        );
                      }
                      return card;
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleQueueLock(BuildContext context, AppThemeTokens t) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!audio.isCurrentQueueLocked) {
      await audio.setYoQueueLocked(true);
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('🔒 Cola de "Yo" bloqueada hasta terminar la vuelta'),
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          '¿Desbloquear cola de "Yo"?',
          style: t.headingFont(TextStyle(color: t.textPrimary, fontSize: 18)),
        ),
        content: Text(
          'Aún te faltan ${audio.upNext.length} canciones para terminar la vuelta actual. Si desbloqueas, podrás mezclar o reordenar la cola.',
          style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Mantener fija', style: TextStyle(color: t.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: t.bg,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desbloquear'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await audio.setYoQueueLocked(false);
      messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('🔓 Cola de "Yo" desbloqueada'),
        ),
      );
    }
  }
}
