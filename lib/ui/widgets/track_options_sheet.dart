import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/database_service.dart';
import '../../services/track_filter_service.dart';
import '../../theme/app_themes.dart';
import '../screens/search_add_screen.dart';

/// Opens the reusable song info & actions modal bottom sheet (`onLongPress`)
/// from Home, Playlist, or Queue.
Future<void> showTrackOptionsSheet(
  BuildContext context,
  AudioController audio,
  TrackItem track, {
  bool? isEditableOverride,
}) async {
  final t = AppThemeTokens.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final isEditable = isEditableOverride ?? audio.isActivePlaylistEditable;

  // Prefer the freshest TrackItem from memory if available.
  final liveTrack = audio.allTracks
      .cast<TrackItem?>()
      .firstWhere((e) => e?.videoId == track.videoId, orElse: () => track)!;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: t.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      var busy = false;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: liveTrack.thumbnailUrl,
                          width: 68,
                          height: 68,
                          memCacheWidth: 160,
                          memCacheHeight: 160,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            width: 68,
                            height: 68,
                            color: t.bg,
                            child: Icon(Icons.music_note_rounded, color: t.textMuted),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              liveTrack.title,
                              style: t.headingFont(TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
                              )),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              liveTrack.displayArtist,
                              style: t.bodyFont(TextStyle(
                                fontSize: 13,
                                color: t.textMuted,
                              )),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _infoChip(t, Icons.schedule_rounded, liveTrack.formattedDuration),
                                _infoChip(t, Icons.tag_rounded, liveTrack.videoId),
                                _infoChip(
                                  t,
                                  liveTrack.isDownloaded
                                      ? Icons.offline_pin_rounded
                                      : Icons.cloud_queue_rounded,
                                  liveTrack.isDownloaded ? 'Offline' : 'Streaming',
                                  accent: liveTrack.isDownloaded ? t.secondary : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: t.border, height: 1),
                  const SizedBox(height: 6),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.queue_play_next_rounded, color: t.primary),
                      title: Text(
                        'Agregar a la cola',
                        style: t.bodyFont(TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        )),
                      ),
                      onTap: () {
                        audio.addToQueueNext(liveTrack);
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(content: Text('En cola siguiente: "${liveTrack.title}"')),
                        );
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        liveTrack.isDownloaded
                            ? Icons.delete_outline_rounded
                            : Icons.download_for_offline_outlined,
                        color: liveTrack.isDownloaded ? Colors.orangeAccent : t.secondary,
                      ),
                      title: Text(
                        liveTrack.isDownloaded ? 'Borrar descarga offline' : 'Descargar offline',
                        style: t.bodyFont(TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        )),
                      ),
                      onTap: () async {
                        Navigator.pop(ctx);
                        if (liveTrack.isDownloaded) {
                          await audio.deleteDownloadedTrack(liveTrack);
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Descarga offline eliminada')),
                          );
                        } else {
                          messenger.showSnackBar(
                            SnackBar(content: Text('Descargando "${liveTrack.title}"...')),
                          );
                          await audio.downloadTrackOffline(liveTrack);
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.category_outlined, color: t.secondary),
                      title: Text(
                        'Género: ${TrackFilterService.inferGenre(liveTrack, customGenres: audio.customGenres)}',
                        style: t.bodyFont(TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        )),
                      ),
                      subtitle: Text(
                        audio.customGenres.containsKey(liveTrack.videoId)
                            ? 'Asignado manualmente • tocar para cambiar'
                            : 'Detectado automáticamente • tocar para corregir',
                        style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                      ),
                      onTap: () async {
                        final picked = await showDialog<String>(
                          context: ctx,
                          builder: (dCtx) => SimpleDialog(
                            backgroundColor: t.surface,
                            title: Text(
                              'Elegir género',
                              style: t.headingFont(TextStyle(
                                color: t.textPrimary,
                                fontSize: 17,
                              )),
                            ),
                            children: [
                              for (final g in TrackFilterService.allGenres)
                                SimpleDialogOption(
                                  onPressed: () => Navigator.pop(dCtx, g),
                                  child: Text(
                                    g,
                                    style: t.bodyFont(TextStyle(
                                      color: TrackFilterService.inferGenre(
                                                liveTrack,
                                                customGenres: audio.customGenres,
                                              ) ==
                                              g
                                          ? t.primary
                                          : t.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    )),
                                  ),
                                ),
                            ],
                          ),
                        );
                        if (picked != null) {
                          await audio.setTrackGenre(liveTrack.videoId, picked);
                          setSheetState(() {});
                          messenger.showSnackBar(
                            SnackBar(content: Text('Género actualizado a "$picked"')),
                          );
                        }
                      },
                    ),
                    if (isEditable) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.swap_horiz_rounded, color: t.primary),
                        title: Text(
                          'Reemplazar canción',
                          style: t.bodyFont(TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          )),
                        ),
                        subtitle: Text(
                          'Elimina esta versión de "Yo" y busca el reemplazo',
                          style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                        ),
                        onTap: () async {
                          Navigator.pop(ctx);
                          if (!context.mounted) return;
                          final replacement = await Navigator.push<TrackItem?>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SearchAddScreen(
                                audio: audio,
                                isReplaceMode: true,
                                initialQuery: liveTrack.title,
                                titleOverride: 'Reemplazar en "Yo"',
                              ),
                            ),
                          );
                          if (replacement == null) return;
                          final oldQueueIdx = audio.queue
                              .indexWhere((e) => e.videoId == liveTrack.videoId);
                          final rm = await audio.removeTrackFromYouTubePlaylist(liveTrack);
                          if (!rm.removed) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'No se pudo eliminar la versión anterior: ${rm.error ?? 'error'}',
                                ),
                              ),
                            );
                            return;
                          }
                          final add = await audio.addTrackToYouTubePlaylist(
                            replacement,
                            playlistId: DatabaseService.defaultPlaylistId,
                            preferredQueueIndex: oldQueueIdx >= 0 ? oldQueueIdx : null,
                          );
                          final msg = add.added
                              ? 'Reemplazada por "${replacement.title}" en "Yo"'
                              : add.alreadyExists
                                  ? '"${replacement.title}" ya estaba en "Yo" (versión anterior eliminada)'
                                  : 'Eliminada anterior, error al agregar reemplazo: ${add.error ?? 'error'}';
                          messenger.showSnackBar(SnackBar(content: Text(msg)));
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.remove_circle_outline_rounded,
                            color: Colors.redAccent),
                        title: Text(
                          'Eliminar de la playlist "Yo"',
                          style: t.bodyFont(const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          )),
                        ),
                        onTap: () async {
                          setSheetState(() => busy = true);
                          final res = await audio.removeTrackFromYouTubePlaylist(liveTrack);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                res.removed
                                    ? (res.error != null
                                        ? '${res.error}: "${liveTrack.title}"'
                                        : 'Eliminada "${liveTrack.title}" de YouTube Music y SQLite')
                                    : 'No se pudo eliminar: ${res.error ?? 'error'}',
                              ),
                            ),
                          );
                        },
                      ),
                    ] else ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.playlist_add_rounded, color: t.primary),
                        title: Text(
                          'Agregar a mi playlist "Yo"',
                          style: t.bodyFont(TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: t.textPrimary,
                          )),
                        ),
                        onTap: () async {
                          setSheetState(() => busy = true);
                          final res = await audio.addTrackToYouTubePlaylist(
                            liveTrack,
                            playlistId: DatabaseService.defaultPlaylistId,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          final msg = res.added
                              ? (res.error != null
                                  ? '${res.error}: "${liveTrack.title}"'
                                  : 'Agregada "${liveTrack.title}" a tu playlist "Yo"')
                              : res.alreadyExists
                                  ? 'Esta canción ya está en tu playlist "Yo"'
                                  : 'No se pudo agregar: ${res.error ?? 'error'}';
                          messenger.showSnackBar(SnackBar(content: Text(msg)));
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _infoChip(AppThemeTokens t, IconData icon, String label, {Color? accent}) {
  final c = accent ?? t.textMuted;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: t.bg,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: t.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: c),
        const SizedBox(width: 4),
        Text(
          label,
          style: t.monoFont(TextStyle(fontSize: 10.5, color: c)),
        ),
      ],
    ),
  );
}

