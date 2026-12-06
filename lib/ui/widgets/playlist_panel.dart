import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';

class PlaylistPanel extends StatefulWidget {
  final AudioController audio;
  final VoidCallback? onTrackSelected;

  const PlaylistPanel({
    super.key,
    required this.audio,
    this.onTrackSelected,
  });

  @override
  State<PlaylistPanel> createState() => _PlaylistPanelState();
}

class _PlaylistPanelState extends State<PlaylistPanel> {
  String _query = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final tracks = audio.displayTracks;
    final filtered = _query.isEmpty
        ? tracks
        : tracks
            .where((tr) =>
                tr.title.toLowerCase().contains(_query) ||
                tr.artist.toLowerCase().contains(_query))
            .toList();

    final titleText = switch (t.id) {
      AppThemeId.batman => 'YO // ARCHIVE',
      AppThemeId.rainbowSix => '/// BREACH PROTOCOL',
      _ => 'Yo',
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: t.surfaceLow,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleText,
                        style: t.headingFont(TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                          letterSpacing: t.id == AppThemeId.batman ? 1.2 : -0.3,
                        )),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tracks.length} canciones • Caché instantáneo',
                        style: t.monoFont(TextStyle(
                          fontSize: 11,
                          color: t.textMuted,
                        )),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Descargar próximas 25 para viaje',
                  onPressed: () => audio.downloadNextForTravel(count: 25),
                  icon: Icon(Icons.download_for_offline_outlined, color: t.secondary, size: 20),
                ),
                IconButton(
                  tooltip: 'Sincronizar playlist de YouTube',
                  onPressed: audio.isSyncing ? null : () => _showSyncDialog(context, audio),
                  icon: audio.isSyncing
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
                        )
                      : Icon(Icons.sync_rounded, color: t.textMuted, size: 20),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                    style: t.bodyFont(TextStyle(fontSize: 13, color: t.textPrimary)),
                    decoration: InputDecoration(
                      hintText: 'Buscar en ${tracks.length} temas...',
                      hintStyle: t.bodyFont(TextStyle(fontSize: 13, color: t.textMuted)),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: t.textMuted),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded, size: 16, color: t.textMuted),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: t.surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(t.cardRadius),
                        borderSide: BorderSide(color: t.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(t.cardRadius),
                        borderSide: BorderSide(color: t.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(t.cardRadius),
                        borderSide: BorderSide(color: t.primary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () {
                    audio.shuffleQueue();
                    widget.onTrackSelected?.call();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: t.primary,
                    foregroundColor: t.bg,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(t.cardRadius),
                    ),
                  ),
                  icon: const Icon(Icons.shuffle_rounded, size: 17),
                  label: Text(
                    'Mezclar',
                    style: t.bodyFont(const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final mode in SortMode.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        selected: audio.sortMode == mode,
                        selectedColor: t.primary.withValues(alpha: 0.22),
                        backgroundColor: t.surface,
                        side: BorderSide(
                          color: audio.sortMode == mode ? t.primary : t.border,
                        ),
                        label: Text(
                          mode.label,
                          style: t.bodyFont(TextStyle(
                            fontSize: 11.5,
                            fontWeight: audio.sortMode == mode
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: audio.sortMode == mode
                                ? t.primary
                                : t.textMuted,
                          )),
                        ),
                        onSelected: (_) => audio.setSortMode(mode),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: audio.isLoadingLibrary
                ? Center(child: CircularProgressIndicator(color: t.primary))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemExtent: 62,
                    itemBuilder: (context, i) {
                      final track = filtered[i];
                      final isCurrent = audio.currentTrack?.videoId == track.videoId;
                      final isDownloading = audio.downloadingIds.contains(track.videoId);

                      return InkWell(
                        onTap: () {
                          audio.playFromList(filtered, i);
                          widget.onTrackSelected?.call();
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isCurrent ? t.surfaceHigh : Colors.transparent,
                            borderRadius: BorderRadius.circular(t.cardRadius),
                            border: isCurrent
                                ? Border.all(color: t.primary.withValues(alpha: 0.5))
                                : null,
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(t.cardRadius * 0.6),
                                child: CachedNetworkImage(
                                  imageUrl: track.thumbnailUrl,
                                  width: 44,
                                  height: 44,
                                  memCacheWidth: 96,
                                  memCacheHeight: 96,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Container(
                                    width: 44,
                                    height: 44,
                                    color: t.surface,
                                    child: Icon(Icons.music_note, color: t.textMuted, size: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.bodyFont(TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                                        color: isCurrent ? t.primary : t.textPrimary,
                                      )),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      track.displayArtist,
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
                              if (isDownloading)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: t.secondary),
                                  ),
                                )
                              else if (track.isDownloaded)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Icon(Icons.offline_pin_rounded, size: 16, color: t.secondary),
                                )
                              else
                                IconButton(
                                  icon: Icon(Icons.download_rounded, size: 17, color: t.textMuted),
                                  tooltip: 'Descargar offline',
                                  onPressed: () => audio.downloadTrackOffline(track),
                                ),
                              Text(
                                track.formattedDuration,
                                style: t.monoFont(TextStyle(
                                  fontSize: 11,
                                  color: t.textMuted,
                                )),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSyncDialog(BuildContext context, AudioController audio) async {
    final t = AppThemeTokens.of(context);
    final ctrl = TextEditingController(
      text: 'https://music.youtube.com/playlist?list=PLVevoCmFADZM',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text('Sincronizar Playlist', style: t.headingFont(TextStyle(color: t.textPrimary))),
        content: TextField(
          controller: ctrl,
          style: t.bodyFont(TextStyle(color: t.textPrimary, fontSize: 13)),
          decoration: InputDecoration(
            hintText: 'URL o ID de YouTube Music (No listada / Pública)',
            hintStyle: TextStyle(color: t.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancelar', style: TextStyle(color: t.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: t.primary, foregroundColor: t.bg),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final url = ctrl.text;
              Navigator.pop(ctx);
              final res = await audio.syncPlaylist(url);
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    res.error != null
                        ? 'Error al sincronizar: ${res.error}'
                        : 'Playlist actualizada: ${res.count} canciones',
                  ),
                ),
              );
            },
            child: const Text('Sincronizar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }
}
