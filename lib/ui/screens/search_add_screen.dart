import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/database_service.dart';
import '../../theme/app_themes.dart';

enum _SearchScope { songs, playlists }

/// Full-screen search and add experience for songs (into "Yo" or replace mode)
/// and public playlists (play temporarily or save as read-only).
class SearchAddScreen extends StatefulWidget {
  final AudioController audio;
  final bool isReplaceMode;
  final String initialQuery;
  final String? titleOverride;
  final VoidCallback? onOpenPlayer;

  const SearchAddScreen({
    super.key,
    required this.audio,
    this.isReplaceMode = false,
    this.initialQuery = '',
    this.titleOverride,
    this.onOpenPlayer,
  });

  @override
  State<SearchAddScreen> createState() => _SearchAddScreenState();
}

class _SearchAddScreenState extends State<SearchAddScreen> {
  late final TextEditingController _searchCtrl;
  _SearchScope _scope = _SearchScope.songs;
  bool _isSearching = false;
  String? _error;
  List<TrackItem> _songResults = const [];
  List<PlaylistSearchItem> _playlistResults = const [];
  String? _busyItemId;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch();
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String? _detectDirectPlaylistId(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.contains('list=') ||
        RegExp(r'^(?:PL|OLAK|RD|UU|LL)[A-Za-z0-9_-]{8,}$').hasMatch(trimmed)) {
      final id = widget.audio.yt.extractPlaylistId(trimmed);
      if (id.isNotEmpty) return id;
    }
    return null;
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;

    setState(() {
      _isSearching = true;
      _error = null;
    });

    try {
      if (_scope == _SearchScope.songs) {
        final found = await widget.audio.yt.searchMusicTracks(q);
        if (!mounted) return;
        setState(() {
          _songResults = found;
          _isSearching = false;
          if (found.isEmpty) {
            _error = 'Sin canciones encontradas para "$q".';
          }
        });
      } else {
        final found = await widget.audio.yt.searchPlaylists(q);
        if (!mounted) return;
        setState(() {
          _playlistResults = found;
          _isSearching = false;
          if (found.isEmpty && _detectDirectPlaylistId(q) == null) {
            _error = 'Sin playlists públicas encontradas para "$q".';
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _error = 'Error al buscar: $e';
      });
    }
  }

  Future<void> _handleAddSong(TrackItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyItemId = item.videoId);
    final res = await widget.audio.addTrackToYouTubePlaylist(
      item,
      playlistId: DatabaseService.defaultPlaylistId,
    );
    if (!mounted) return;
    setState(() => _busyItemId = null);
    final msg = res.added
        ? (res.error != null
            ? '${res.error}: "${item.title}"'
            : 'Agregada "${item.title}" a tu playlist "Yo"')
        : res.alreadyExists
            ? 'Esta canción ya está en tu playlist "Yo"'
            : 'No se pudo agregar: ${res.error ?? 'error desconocido'}';
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _handlePlayTempPlaylist(String playlistId, String label) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyItemId = 'play_$playlistId');
    final res = await widget.audio.playTemporaryPlaylist(playlistId);
    if (!mounted) return;
    setState(() => _busyItemId = null);
    if (res.error != null) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo reproducir: ${res.error}')),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Reproduciendo "$label" (${res.count} temas iniciales)')),
    );
    widget.onOpenPlayer?.call();
    Navigator.pop(context);
  }

  Future<void> _handleSavePlaylist(String playlistId, String? title) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyItemId = 'save_$playlistId');
    final res = await widget.audio.addExternalPlaylist(
      playlistId,
      customTitle: title,
    );
    if (!mounted) return;
    setState(() => _busyItemId = null);
    final msg = res.error != null
        ? 'Error al guardar: ${res.error}'
        : 'Guardada en biblioteca (${res.count} canciones, solo lectura)';
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final directPlaylistId = _scope == _SearchScope.playlists
        ? _detectDirectPlaylistId(_searchCtrl.text)
        : null;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.surfaceLow,
        foregroundColor: t.textPrimary,
        elevation: 0,
        title: Text(
          widget.titleOverride ??
              (widget.isReplaceMode ? 'Reemplazar canción' : 'Buscar en YouTube Music'),
          style: t.headingFont(TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: t.textPrimary,
          )),
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(widget.isReplaceMode ? 68 : 114),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: widget.initialQuery.trim().isEmpty,
                        textInputAction: TextInputAction.search,
                        style: t.bodyFont(TextStyle(color: t.textPrimary, fontSize: 14)),
                        onSubmitted: (_) => _runSearch(),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: _scope == _SearchScope.songs
                              ? 'Buscar canción o artista...'
                              : 'Buscar playlist o pegar URL (?list=...)...',
                          hintStyle: TextStyle(color: t.textMuted, fontSize: 13.5),
                          prefixIcon: Icon(Icons.search_rounded, color: t.textMuted, size: 20),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(Icons.close_rounded, color: t.textMuted, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _songResults = const [];
                                      _playlistResults = const [];
                                      _error = null;
                                    });
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: t.surface,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: t.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: t.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: t.primary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _isSearching ? null : _runSearch,
                      style: FilledButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: t.bg,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Buscar'),
                    ),
                  ],
                ),
                if (!widget.isReplaceMode) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Canciones')),
                          selected: _scope == _SearchScope.songs,
                          selectedColor: t.primary.withValues(alpha: 0.2),
                          backgroundColor: t.surface,
                          side: BorderSide(
                            color: _scope == _SearchScope.songs ? t.primary : t.border,
                          ),
                          labelStyle: t.bodyFont(TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _scope == _SearchScope.songs ? t.primary : t.textMuted,
                          )),
                          onSelected: (_) {
                            setState(() {
                              _scope = _SearchScope.songs;
                              _error = null;
                            });
                            if (_searchCtrl.text.trim().isNotEmpty && _songResults.isEmpty) {
                              _runSearch();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Playlists')),
                          selected: _scope == _SearchScope.playlists,
                          selectedColor: t.primary.withValues(alpha: 0.2),
                          backgroundColor: t.surface,
                          side: BorderSide(
                            color: _scope == _SearchScope.playlists ? t.primary : t.border,
                          ),
                          labelStyle: t.bodyFont(TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _scope == _SearchScope.playlists ? t.primary : t.textMuted,
                          )),
                          onSelected: (_) {
                            setState(() {
                              _scope = _SearchScope.playlists;
                              _error = null;
                            });
                            if (_searchCtrl.text.trim().isNotEmpty &&
                                _playlistResults.isEmpty &&
                                _detectDirectPlaylistId(_searchCtrl.text) == null) {
                              _runSearch();
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (audio.ytAuth.needsDesktopClientConfig && _scope == _SearchScope.songs && !widget.isReplaceMode)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: t.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.primary.withValues(alpha: 0.35)),
              ),
              child: Text(
                'En Linux configura primero tu Client ID / Secret OAuth en Ajustes para poder agregar a "Yo".',
                style: t.bodyFont(TextStyle(fontSize: 12, color: t.textPrimary)),
              ),
            ),
          Expanded(
            child: _isSearching
                ? Center(child: CircularProgressIndicator(color: t.primary))
                : _error != null && directPlaylistId == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 14)),
                          ),
                        ),
                      )
                    : _scope == _SearchScope.songs
                        ? _buildSongsBody(t, audio)
                        : _buildPlaylistsBody(t, audio, directPlaylistId),
          ),
        ],
      ),
    );
  }

  Widget _buildSongsBody(AppThemeTokens t, AudioController audio) {
    if (_songResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.isReplaceMode
                ? 'Elige la canción nueva para reemplazar en "Yo".'
                : 'Busca canciones gratis vía InnerTube (sin gastar cuota Data API).',
            textAlign: TextAlign.center,
            style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13.5)),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _songResults.length,
      separatorBuilder: (_, _) => Divider(color: t.border, height: 1, indent: 84),
      itemBuilder: (context, i) {
        final item = _songResults[i];
        final alreadyInYo = audio.activePlaylistId == DatabaseService.defaultPlaylistId &&
            audio.allTracks.any((x) => x.videoId == item.videoId);
        final isBusy = _busyItemId == item.videoId;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          onTap: widget.isReplaceMode
              ? () => Navigator.pop(context, item)
              : () async {
                  await audio.previewTrack(item);
                  widget.onOpenPlayer?.call();
                },
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CachedNetworkImage(
              imageUrl: item.thumbnailUrl,
              width: 56,
              height: 56,
              memCacheWidth: 140,
              memCacheHeight: 140,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => Container(
                width: 56,
                height: 56,
                color: t.surface,
                child: Icon(Icons.music_note_rounded, color: t.textMuted),
              ),
            ),
          ),
          title: Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodyFont(TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            )),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              '${item.displayArtist} • ${item.formattedDuration}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
            ),
          ),
          trailing: widget.isReplaceMode
              ? FilledButton.tonal(
                  onPressed: () => Navigator.pop(context, item),
                  child: const Text('Elegir'),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Preescuchar',
                      icon: Icon(Icons.play_arrow_rounded, color: t.textPrimary),
                      onPressed: () async {
                        await audio.previewTrack(item);
                        widget.onOpenPlayer?.call();
                      },
                    ),
                    if (isBusy)
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (alreadyInYo)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.check_circle_rounded, color: t.secondary, size: 22),
                      )
                    else
                      IconButton(
                        tooltip: 'Agregar a "Yo"',
                        icon: Icon(Icons.add_circle_outline_rounded, color: t.primary),
                        onPressed: _busyItemId != null ? null : () => _handleAddSong(item),
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildPlaylistsBody(
    AppThemeTokens t,
    AudioController audio,
    String? directPlaylistId,
  ) {
    if (_playlistResults.isEmpty && directPlaylistId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Busca playlists públicas o pega un link (?list=...) para reproducir al instante o guardar en tu biblioteca.',
            textAlign: TextAlign.center,
            style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13.5)),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (directPlaylistId != null)
          _playlistActionCard(
            t: t,
            audio: audio,
            playlistId: directPlaylistId,
            title: 'Link directo detectado',
            subtitle: 'ID: $directPlaylistId',
            thumbnailUrl: '',
          ),
        for (final pl in _playlistResults)
          _playlistActionCard(
            t: t,
            audio: audio,
            playlistId: pl.playlistId,
            title: pl.title,
            subtitle: '${pl.author} • ${pl.trackCountText}',
            thumbnailUrl: pl.thumbnailUrl,
          ),
      ],
    );
  }

  Widget _playlistActionCard({
    required AppThemeTokens t,
    required AudioController audio,
    required String playlistId,
    required String title,
    required String subtitle,
    required String thumbnailUrl,
  }) {
    final saved = audio.playlists.any((p) => p.id == playlistId);
    final playingNow = _busyItemId == 'play_$playlistId';
    final savingNow = _busyItemId == 'save_$playlistId';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: thumbnailUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: thumbnailUrl,
                        width: 56,
                        height: 56,
                        memCacheWidth: 140,
                        memCacheHeight: 140,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 56,
                        height: 56,
                        color: t.bg,
                        child: Icon(Icons.playlist_play_rounded, color: t.primary, size: 28),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.headingFont(TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary,
                      )),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busyItemId != null
                      ? null
                      : () => _handlePlayTempPlaylist(playlistId, title),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.textPrimary,
                    side: BorderSide(color: t.border),
                  ),
                  icon: playingNow
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Reproducir ahora'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: saved || _busyItemId != null
                      ? null
                      : () => _handleSavePlaylist(
                            playlistId,
                            title == 'Link directo detectado' ? null : title,
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: saved ? t.surfaceHigh : t.primary,
                    foregroundColor: saved ? t.textMuted : t.bg,
                  ),
                  icon: savingNow
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          saved ? Icons.check_rounded : Icons.bookmark_add_outlined,
                          size: 17,
                        ),
                  label: Text(saved ? 'En biblioteca' : 'Guardar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
