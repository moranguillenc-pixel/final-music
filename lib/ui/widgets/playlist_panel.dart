import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import '../screens/search_add_screen.dart';
import 'track_options_sheet.dart';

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

    final defaultTitle = switch (t.id) {
      AppThemeId.batman => 'YO // ARCHIVE',
      AppThemeId.rainbowSix => '/// BREACH PROTOCOL',
      _ => 'Yo',
    };
    final activePl = audio.activePlaylist;
    final titleText = activePl.isEditable ? defaultTitle : activePl.title;

    final isStitchHeader = t.isStitchTheme;
    final hasHardShadow = t.hasStitchHardShadow;
    final stitchTag = t.stitchPlaylistTag;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: t.surfaceLow,
      child: Column(
        children: [
          Container(
            margin: isStitchHeader
                ? const EdgeInsets.fromLTRB(14, 12, 14, 10)
                : EdgeInsets.zero,
            padding: isStitchHeader
                ? const EdgeInsets.fromLTRB(14, 10, 8, 10)
                : const EdgeInsets.fromLTRB(16, 16, 16, 8),
            decoration: isStitchHeader
                ? BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(t.cardRadius),
                    border: Border.all(
                      color: t.border,
                      width: hasHardShadow ? 1.8 : 1.0,
                    ),
                    boxShadow: hasHardShadow
                        ? [
                            BoxShadow(
                              color: t.primary,
                              offset: const Offset(3, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : null,
                  )
                : null,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (stitchTag != null) ...[
                        Text(
                          stitchTag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.monoFont(TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: t.secondary,
                            letterSpacing: 1.0,
                          )),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        titleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.headingFont(TextStyle(
                          fontSize: isStitchHeader ? 24 : 22,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                          letterSpacing: t.archetype == ThemeArchetype.tacticalHud
                              ? 1.1
                              : (t.id == AppThemeId.rogue ? 0.8 : -0.2),
                        )),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activePl.isEditable
                            ? '${tracks.length} canciones • Editable'
                            : '${tracks.length} canciones • Solo lectura',
                        style: t.monoFont(TextStyle(
                          fontSize: 11,
                          color: t.textMuted,
                        )),
                      ),
                    ],
                  ),
                ),
                if (activePl.isEditable)
                  IconButton(
                    tooltip: 'Buscar canciones y playlists en YouTube Music',
                    onPressed: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SearchAddScreen(
                            audio: audio,
                            onOpenPlayer: widget.onTrackSelected,
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.add_circle_outline_rounded, color: t.primary, size: 21),
                  ),
                IconButton(
                  tooltip: 'Descargar próximas 25 para viaje',
                  onPressed: () => audio.downloadNextForTravel(count: 25),
                  icon: Icon(Icons.download_for_offline_outlined, color: t.secondary, size: 20),
                ),
                GestureDetector(
                  onLongPress: audio.isSyncing
                      ? null
                      : () => _syncActivePlaylist(context, audio, fullSync: true),
                  child: IconButton(
                    tooltip: 'Toca: sinc. rápida • Mantén: sinc. completa',
                    onPressed: audio.isSyncing
                        ? null
                        : () => _syncActivePlaylist(context, audio, fullSync: false),
                    icon: audio.isSyncing
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: t.primary),
                          )
                        : Icon(Icons.sync_rounded, color: t.textMuted, size: 20),
                  ),
                ),
              ],
            ),
          ),
          // Multi-playlist selector chips ("Yo" + external playlists + Import)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final pl in audio.playlists) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onLongPress: !pl.isEditable
                            ? () => _confirmDeleteExternalPlaylist(context, audio, pl)
                            : null,
                        child: ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!pl.isEditable) ...[
                                Icon(
                                  Icons.public_rounded,
                                  size: 13,
                                  color: pl.id == audio.activePlaylistId
                                      ? t.primary
                                      : t.textMuted,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(pl.title),
                            ],
                          ),
                          selected: pl.id == audio.activePlaylistId,
                          selectedColor: t.primary.withValues(alpha: 0.2),
                          backgroundColor: t.surface,
                          side: BorderSide(
                            color: pl.id == audio.activePlaylistId ? t.primary : t.border,
                          ),
                          labelStyle: t.bodyFont(TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: pl.id == audio.activePlaylistId
                                ? t.primary
                                : t.textPrimary,
                          )),
                          onSelected: (_) => audio.switchPlaylist(pl.id),
                        ),
                      ),
                    ),
                  ],
                  ActionChip(
                    avatar: Icon(Icons.playlist_add_rounded, size: 16, color: t.secondary),
                    label: Text(
                      'Importar',
                      style: t.bodyFont(TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: t.secondary,
                      )),
                    ),
                    backgroundColor: t.surface,
                    side: BorderSide(color: t.border),
                    onPressed: audio.isSyncing ? null : () => _showImportPlaylistDialog(context, audio),
                  ),
                ],
              ),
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
                : t.id == AppThemeId.rogue
                    ? GridView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.86,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, i) =>
                            _buildRogueCard(context, t, audio, filtered, i),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 14),
                        itemCount: filtered.length,
                        itemExtent: 64,
                        itemBuilder: (context, i) =>
                            _buildThemedTrackRow(context, t, audio, filtered, i),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildRogueCard(
    BuildContext context,
    AppThemeTokens t,
    AudioController audio,
    List<TrackItem> filtered,
    int i,
  ) {
    final track = filtered[i];
    final isCurrent = audio.currentTrack?.videoId == track.videoId;
    final isDownloading = audio.downloadingIds.contains(track.videoId);

    return InkWell(
      onTap: () {
        audio.playFromList(filtered, i);
        widget.onTrackSelected?.call();
      },
      onLongPress: () => showTrackOptionsSheet(context, audio, track),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isCurrent ? t.surfaceHigh : t.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isCurrent ? t.primary : Colors.black,
            width: isCurrent ? 2.2 : 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: isCurrent ? t.primary : t.secondary,
              offset: const Offset(3, 3),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'X-${(i + 1).toString().padLeft(2, '0')}',
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: t.primary,
                  )),
                ),
                if (isDownloading)
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: t.secondary,
                    ),
                  )
                else if (track.isDownloaded)
                  Icon(Icons.offline_pin_rounded, size: 14, color: t.secondary)
                else
                  Text(
                    track.formattedDuration,
                    style: t.monoFont(TextStyle(fontSize: 9.5, color: t.textMuted)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: CachedNetworkImage(
                  imageUrl: track.thumbnailUrl,
                  width: double.infinity,
                  memCacheWidth: 220,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    color: t.surfaceLow,
                    alignment: Alignment.center,
                    child: Icon(Icons.music_note, color: t.textMuted, size: 20),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isCurrent ? t.primary : t.textPrimary,
              )),
            ),
            Text(
              track.displayArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(fontSize: 10.5, color: t.textMuted)),
            ),
          ],
        ),
      ),
    );
  }

  String _trackPrefix(AppThemeId id, int i) => switch (id) {
        AppThemeId.rainbowSix => 'OP-${(i + 1).toString().padLeft(2, '0')}',
        AppThemeId.farCry5 => 'A${i + 1}',
        AppThemeId.spiderman => '#${i + 1}',
        _ => '',
      };

  Widget _buildThemedTrackRow(
    BuildContext context,
    AppThemeTokens t,
    AudioController audio,
    List<TrackItem> filtered,
    int i,
  ) {
    final track = filtered[i];
    final isCurrent = audio.currentTrack?.videoId == track.videoId;
    final isDownloading = audio.downloadingIds.contains(track.videoId);

    final isR6 = t.id == AppThemeId.rainbowSix;
    final isFarCry = t.id == AppThemeId.farCry5;
    final isSpider = t.id == AppThemeId.spiderman;
    final isGoku = t.id == AppThemeId.goku;
    final isEditorial = t.id == AppThemeId.blackCat ||
        t.id == AppThemeId.floresMarchitas ||
        t.id == AppThemeId.adaWong ||
        t.id == AppThemeId.wonderWoman;
    final prefix = _trackPrefix(t.id, i);

    BoxDecoration rowDeco;
    if (isR6 || isGoku) {
      rowDeco = BoxDecoration(
        color: isCurrent ? t.surfaceHigh : Colors.transparent,
        border: Border(
          left: BorderSide(
            color: isCurrent ? t.primary : Colors.transparent,
            width: 3,
          ),
        ),
      );
    } else if (isFarCry || isEditorial) {
      rowDeco = BoxDecoration(
        color: isCurrent ? t.primary.withValues(alpha: 0.08) : Colors.transparent,
        border: Border(
          bottom: BorderSide(color: t.border.withValues(alpha: 0.45)),
        ),
      );
    } else if (isSpider) {
      rowDeco = BoxDecoration(
        color: isCurrent ? t.surfaceHigh : t.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isCurrent ? Colors.black : t.border.withValues(alpha: 0.7),
          width: isCurrent ? 1.8 : 1.0,
        ),
        boxShadow: isCurrent
            ? [BoxShadow(color: t.secondary, offset: const Offset(2.5, 2.5))]
            : null,
      );
    } else {
      rowDeco = BoxDecoration(
        color: isCurrent ? t.surfaceHigh : Colors.transparent,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: isCurrent
            ? Border.all(color: t.primary.withValues(alpha: 0.55))
            : null,
      );
    }

    return InkWell(
      onTap: () {
        audio.playFromList(filtered, i);
        widget.onTrackSelected?.call();
      },
      onLongPress: () => showTrackOptionsSheet(context, audio, track),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.symmetric(
          horizontal: isEditorial || isFarCry ? 14 : 10,
          vertical: isEditorial || isFarCry ? 0 : 2,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: rowDeco,
        child: Row(
          children: [
            if (prefix.isNotEmpty) ...[
              SizedBox(
                width: isR6 ? 38 : 26,
                child: Text(
                  prefix,
                  style: t.monoFont(TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: isCurrent ? t.primary : t.secondary,
                  )),
                ),
              ),
              const SizedBox(width: 4),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(
                isEditorial ? 2 : t.cardRadius * 0.6,
              ),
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
                    style: (isEditorial ? t.headingFont : t.bodyFont)(TextStyle(
                      fontSize: isEditorial ? 14.5 : 13.5,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent ? t.primary : t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.displayArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (isFarCry || isR6 ? t.monoFont : t.bodyFont)(TextStyle(
                      fontSize: 11,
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
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.secondary,
                  ),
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
  }

  Future<void> _syncActivePlaylist(
    BuildContext context,
    AudioController audio, {
    bool fullSync = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final activeTitle = audio.activePlaylist.title;
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          fullSync
              ? 'Sincronización completa de "$activeTitle"...'
              : 'Sincronización rápida de "$activeTitle"...',
        ),
      ),
    );
    final res = await audio.syncPlaylist(fullSync: fullSync);
    if (!mounted) return;
    final String summary;
    if (res.error != null) {
      summary = 'Error al sincronizar: ${res.error}';
    } else if (res.isIncremental) {
      summary = res.count == 0
          ? 'Sinc. rápida: al día (${res.unavailableCount} no disponibles, ${res.duplicateCount} duplicadas)'
          : 'Sinc. rápida: +${res.count} nuevas (${res.unavailableCount} no disponibles, ${res.duplicateCount} duplicadas)';
    } else {
      summary = 'Sinc. completa: ${res.count} canciones (${res.unavailableCount} no disponibles, ${res.duplicateCount} duplicadas)';
    }
    messenger.showSnackBar(SnackBar(content: Text(summary)));
  }

  Future<void> _showImportPlaylistDialog(BuildContext context, AudioController audio) async {
    final t = AppThemeTokens.of(context);
    final urlCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          'Importar Playlist Externa',
          style: t.headingFont(TextStyle(color: t.textPrimary, fontSize: 18)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: urlCtrl,
              autofocus: true,
              style: t.bodyFont(TextStyle(color: t.textPrimary, fontSize: 13)),
              decoration: InputDecoration(
                labelText: 'URL o ID de YouTube / YT Music',
                hintText: 'https://music.youtube.com/playlist?list=...',
                labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
                hintStyle: TextStyle(color: t.textMuted, fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              style: t.bodyFont(TextStyle(color: t.textPrimary, fontSize: 13)),
              decoration: InputDecoration(
                labelText: 'Nombre (opcional, ej. Navidad)',
                labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
              ),
            ),
          ],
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
              final url = urlCtrl.text.trim();
              final title = titleCtrl.text.trim();
              if (url.isEmpty) return;
              Navigator.pop(ctx);
              final res = await audio.addExternalPlaylist(url, customTitle: title);
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    res.error != null
                        ? 'Error al importar: ${res.error}'
                        : 'Playlist importada: ${res.count} (${res.unavailableCount} no disponibles, ${res.duplicateCount} duplicadas)',
                  ),
                ),
              );
            },
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    urlCtrl.dispose();
    titleCtrl.dispose();
  }

  Future<void> _confirmDeleteExternalPlaylist(
    BuildContext context,
    AudioController audio,
    PlaylistMeta pl,
  ) async {
    final t = AppThemeTokens.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          'Eliminar "${pl.title}"',
          style: t.headingFont(TextStyle(color: t.textPrimary, fontSize: 18)),
        ),
        content: Text(
          'Se eliminará esta playlist externa de tu biblioteca local (no afecta YouTube ni tu playlist "Yo").',
          style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: t.textMuted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await audio.removeExternalPlaylist(pl.id);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Playlist "${pl.title}" eliminada de tu biblioteca')),
      );
    }
  }

}
