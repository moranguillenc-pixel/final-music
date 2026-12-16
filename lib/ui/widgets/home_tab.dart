import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/database_service.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'stitch_theme_heroes.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';
import 'track_options_sheet.dart';
import 'wrapped_screen.dart';

class _QuickItem {
  final IconData icon;
  final String code;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  const _QuickItem({
    required this.icon,
    required this.code,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });
}

class HomeTab extends StatefulWidget {
  final AudioController audio;
  final VoidCallback onOpenPlaylist;
  final VoidCallback onOpenPlayer;

  const HomeTab({
    super.key,
    required this.audio,
    required this.onOpenPlaylist,
    required this.onOpenPlayer,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  @override
  void initState() {
    super.initState();
    widget.audio.refreshHomeStats();
  }

  Future<void> _loadStats() => widget.audio.refreshHomeStats(force: true);

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final offlineCount = audio.allTracks.where((tr) => tr.isDownloaded).length;

    final quickItems = [
      _QuickItem(
        icon: Icons.queue_music_rounded,
        code: 'CH-01',
        title: 'Playlist',
        subtitle: '${audio.allTracks.length}',
        accent: t.primary,
        onTap: widget.onOpenPlaylist,
      ),
      _QuickItem(
        icon: Icons.offline_pin_rounded,
        code: 'CH-02',
        title: 'Viaje',
        subtitle: '$offlineCount',
        accent: t.secondary,
        onTap: () => audio.downloadNextForTravel(count: 25),
      ),
      _QuickItem(
        icon: Icons.shuffle_rounded,
        code: 'CH-03',
        title: 'Mezcla Rápida',
        subtitle: 'Al azar',
        accent: t.primary,
        onTap: () {
          audio.shuffleQueue();
          widget.onOpenPlayer();
        },
      ),
    ];

    return RefreshIndicator(
      color: t.primary,
      onRefresh: _loadStats,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _StaggeredEntrance(
            delayMs: 0,
            child: AnimatedBuilder(
              animation: Listenable.merge([audio, audio.settings]),
              builder: (_, _) => _buildHeroBanner(t, audio),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),
                _StaggeredEntrance(
                  delayMs: 60,
                  child: _sectionHeader(t, 'Accesos rápidos', '${audio.allTracks.length} temas'),
                ),
                const SizedBox(height: 10),
                _StaggeredEntrance(
                  delayMs: 100,
                  child: _buildQuickAccessSection(t, quickItems),
                ),
                AnimatedBuilder(
                  animation: audio,
                  builder: (_, _) {
                    final mixes = audio.cachedMixes;
                    final recs = audio.cachedRecommendations;
                    final rec = audio.cachedRecent;
                    final tp = audio.cachedTop;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (mixes.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _sectionHeader(
                            t,
                            'Mixes para ti',
                            '',
                            trailingAction: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: t.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => _showAllMixesSheet(context, audio),
                              icon: const Icon(Icons.search_rounded, size: 15),
                              label: Text(
                                'Ver todos',
                                style: t.bodyFont(TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: t.primary,
                                )),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildMixCarousel(t, audio, mixes),
                        ],
                        if (audio.isLoadingRecommendations && recs.isEmpty) ...[
                          const SizedBox(height: 24),
                          _sectionHeader(t, 'Recomendados para ti', ''),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 80,
                            child: Center(child: CircularProgressIndicator(color: t.primary, strokeWidth: 2)),
                          ),
                        ] else if (recs.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _sectionHeader(
                            t,
                            'Recomendados para ti',
                            '',
                            trailingAction: IconButton(
                              tooltip: 'Actualizar recomendados',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(Icons.refresh_rounded, size: 18, color: t.textMuted),
                              onPressed: () => audio.refreshRecommendations(force: true),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildRecommendationsCarousel(t, audio, recs),
                        ],
                        if (rec.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _sectionHeader(t, 'Escuchadas recientemente', ''),
                          const SizedBox(height: 10),
                          _buildTrackCarousel(t, audio, rec),
                        ],
                        if (tp.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _sectionHeader(t, 'Tus más escuchadas', ''),
                          const SizedBox(height: 10),
                          _buildTrackCarousel(t, audio, tp),
                        ],
                        const SizedBox(height: 24),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => openWrappedScreen(context, audio.db),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  t.primary.withValues(alpha: 0.22),
                                  t.surface.withValues(alpha: 0.85),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: t.primary.withValues(alpha: 0.42),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  color: t.primary,
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tu Wrapped',
                                        style: t.bodyFont(TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: t.textPrimary,
                                        )),
                                      ),
                                      Text(
                                        'Horas escuchadas, artistas y canciones top',
                                        style: t.bodyFont(TextStyle(
                                          fontSize: 11,
                                          color: t.textMuted,
                                        )),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 14,
                                  color: t.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(AppThemeTokens t, AudioController audio) {
    if (t.isStitchTheme) {
      return StitchThemeHero(
        tokens: t,
        audio: audio,
        onPlayToggle: () {
          if (audio.currentTrack != null) {
            audio.togglePlayPause();
          } else {
            audio.playAt(0);
          }
          widget.onOpenPlayer();
        },
        onShuffle: () {
          audio.shuffleQueue();
          widget.onOpenPlayer();
        },
      );
    }

    final isWide = MediaQuery.sizeOf(context).width >= 640;
    final isCentered = t.archetype == ThemeArchetype.atmosphericMinimal;
    final isEditorial = t.archetype == ThemeArchetype.editorialNoir;
    final isTactical = t.archetype == ThemeArchetype.tacticalHud;
    final isEnergy = t.archetype == ThemeArchetype.energyAura;
    final isAnalog = t.archetype == ThemeArchetype.analogField;

    final bannerBody = SizedBox(
      height: isWide ? 245 : 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (t.bannerAsset != null)
            Image.asset(
              t.bannerAsset!,
              fit: BoxFit.cover,
              cacheWidth: 960,
              alignment: const Alignment(0, -0.45),
            )
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [t.primary.withValues(alpha: 0.25), t.surfaceLow],
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: isEditorial || isCentered
                    ? Alignment.topCenter
                    : Alignment.centerLeft,
                end: isEditorial || isCentered
                    ? Alignment.bottomCenter
                    : Alignment.centerRight,
                colors: isEditorial
                    ? [
                        t.bg.withValues(alpha: 0.18),
                        t.bg.withValues(alpha: 0.65),
                        t.bg,
                      ]
                    : isCentered
                        ? [
                            t.bg.withValues(alpha: 0.25),
                            t.bg.withValues(alpha: 0.72),
                            t.bg.withValues(alpha: 0.94),
                          ]
                        : [
                            t.bg.withValues(alpha: 0.94),
                            t.bg.withValues(alpha: 0.66),
                            t.bg.withValues(alpha: 0.14),
                          ],
              ),
            ),
          ),
          if (!isEditorial)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [t.bg.withValues(alpha: 0.65), Colors.transparent],
                ),
              ),
            ),
          if (isTactical)
            Positioned(
              top: 12,
              right: 16,
              child: Text(
                'SYS.ONLINE // 200HZ',
                style: t.monoFont(TextStyle(
                  fontSize: 9.5,
                  color: t.primary.withValues(alpha: 0.85),
                  letterSpacing: 1.4,
                )),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment:
                  isCentered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  isAnalog ? 'FREQ // ${t.heroTag}' : t.heroTag,
                  textAlign: isCentered ? TextAlign.center : TextAlign.start,
                  style: t.monoFont(TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: t.secondary,
                    letterSpacing: 1.5,
                  )),
                ),
                const SizedBox(height: 6),
                Text(
                  t.heroTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: isCentered ? TextAlign.center : TextAlign.start,
                  style: t.headingFont(TextStyle(
                    fontSize: isWide ? 31 : 23,
                    fontWeight: FontWeight.w800,
                    color: t.textPrimary,
                    height: 1.06,
                  )),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment:
                      isCentered ? MainAxisAlignment.center : MainAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (audio.isPlaying) ...[
                      MicroEqualizer(
                        isPlaying: audio.isPlaying,
                        color: t.primary,
                        width: 14,
                        height: 11,
                        barCount: 3,
                      ),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        audio.currentTrack != null
                            ? 'En cola: ${audio.currentTrack!.title}'
                            : '${audio.allTracks.length} canciones sincronizadas',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyFont(TextStyle(fontSize: 12.5, color: t.textMuted)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: isCentered ? WrapAlignment.center : WrapAlignment.start,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TactileInteractive(
                      onTap: () {
                        if (audio.currentTrack != null) {
                          audio.togglePlayPause();
                        } else {
                          audio.playAt(0);
                        }
                        widget.onOpenPlayer();
                      },
                      builder: (_, pressed, hovered) => Container(
                        decoration: isEnergy
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(t.cardRadius),
                                boxShadow: [
                                  BoxShadow(
                                    color: t.primary.withValues(alpha: hovered ? 0.55 : 0.35),
                                    blurRadius: hovered ? 22 : 16,
                                  ),
                                ],
                              )
                            : null,
                        child: Material(
                          color: t.primary,
                          shape: themedButtonShape(t, cut: 10),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedPlayPauseIcon(
                                  isPlaying: audio.isPlaying,
                                  color: t.bg,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  audio.isPlaying ? 'Pausar' : 'Reproducir',
                                  style: TextStyle(
                                    color: t.bg,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    TactileInteractive(
                      onTap: () {
                        audio.shuffleQueue();
                        widget.onOpenPlayer();
                      },
                      builder: (_, _, hovered) => Material(
                        color: t.bg.withValues(alpha: hovered ? 0.65 : 0.48),
                        shape: themedButtonShape(t, cut: 10),
                        clipBehavior: Clip.antiAlias,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: hovered ? t.primary : t.border),
                            borderRadius: isCentered
                                ? BorderRadius.circular(999)
                                : BorderRadius.circular(t.cardRadius),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shuffle_rounded, size: 16, color: t.textPrimary),
                              const SizedBox(width: 6),
                              Text(
                                'Mezclar Cola',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: t.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isEditorial) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: bannerBody,
      );
    }

    return wrapArchetypeSurface(
      t,
      child: wrapThemeShape(
        t,
        cut: 16,
        child: Container(
          decoration: themedCardDecoration(t, highlighted: isEnergy),
          clipBehavior: Clip.antiAlias,
          child: bannerBody,
        ),
      ),
    );
  }

  Widget _buildQuickAccessSection(AppThemeTokens t, List<_QuickItem> items) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            _quickPill(t, items[i]),
          ],
        ],
      ),
    );
  }

  Widget _quickPill(AppThemeTokens t, _QuickItem item) {
    final useCustomShape = t.shape != ThemeShape.rounded;
    return TactileInteractive(
      onTap: item.onTap,
      pressedScale: useCustomShape ? t.motion.pressedScale : 0.95,
      duration: useCustomShape ? t.motion.duration : null,
      curve: useCustomShape ? t.motion.curve : null,
      builder: (_, pressed, hovered) {
        final borderCol = hovered
            ? item.accent.withValues(alpha: 0.75)
            : t.border;
        final deco = useCustomShape
            ? ShapeDecoration(
                color: pressed || hovered ? t.surfaceHigh : t.surface,
                shape: themedShapeBorder(
                  t,
                  cut: 10,
                  side: BorderSide(color: borderCol, width: 1.2),
                ),
              )
            : BoxDecoration(
                color: pressed || hovered ? t.surfaceHigh : t.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: borderCol),
              );
        return AnimatedContainer(
          duration: t.motion.duration,
          curve: t.motion.curve,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: deco,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon, color: item.accent, size: 17),
              const SizedBox(width: 8),
              Text(
                item.title,
                style: t.headingFont(TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                )),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: item.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(useCustomShape ? 4 : 999),
                ),
                child: Text(
                  item.subtitle,
                  style: t.monoFont(TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: item.accent,
                  )),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTrackCarousel(
    AppThemeTokens t,
    AudioController audio,
    List<WrappedSongStat> items,
  ) {
    final artRadius = (t.cardRadius * 0.95).clamp(10.0, 18.0);
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final item = items[i];
          return SizedBox(
            width: 152,
            child: TactileInteractive(
              pressedScale: 0.96,
              onLongPress: () {
                final existing = audio.allTracks.cast<TrackItem?>().firstWhere(
                      (tr) => tr?.videoId == item.videoId,
                      orElse: () => null,
                    );
                final track = existing ??
                    TrackItem(
                      videoId: item.videoId,
                      title: item.title,
                      artist: item.artist,
                      durationSeconds: 0,
                      thumbnailUrl: item.thumbnailUrl,
                      position: 0,
                    );
                showTrackOptionsSheet(context, audio, track);
              },
              onTap: () {
                final idx = audio.displayTracks.indexWhere((tr) => tr.videoId == item.videoId);
                if (idx >= 0) {
                  audio.playFromList(audio.displayTracks, idx);
                } else {
                  audio.playFromList([
                    TrackItem(
                      videoId: item.videoId,
                      title: item.title,
                      artist: item.artist,
                      durationSeconds: 0,
                      thumbnailUrl: item.thumbnailUrl,
                      position: 0,
                    ),
                  ], 0);
                }
                widget.onOpenPlayer();
              },
              builder: (_, pressed, hovered) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 152,
                    height: 152,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(artRadius),
                      border: Border.all(
                        color: hovered
                            ? t.primary.withValues(alpha: 0.6)
                            : t.border.withValues(alpha: 0.8),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: pressed ? 0.25 : 0.38),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(artRadius),
                      child: CachedNetworkImage(
                        imageUrl: item.thumbnailUrl,
                        width: 152,
                        height: 152,
                        memCacheWidth: 320,
                        memCacheHeight: 320,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.headingFont(TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMixCarousel(
    AppThemeTokens t,
    AudioController audio,
    List<ArtistMix> mixes,
  ) {
    final artRadius = (t.cardRadius * 0.95).clamp(10.0, 18.0);
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: mixes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final mix = mixes[i];
          return SizedBox(
            width: 152,
            child: TactileInteractive(
              pressedScale: 0.96,
              onTap: () {
                audio.playFromList(mix.tracks, 0, isExternalContext: true);
                widget.onOpenPlayer();
              },
              builder: (_, pressed, hovered) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 152,
                    height: 152,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(artRadius),
                      border: Border.all(
                        color: hovered
                            ? t.primary.withValues(alpha: 0.6)
                            : t.border.withValues(alpha: 0.8),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: pressed ? 0.25 : 0.38),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(artRadius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: mix.thumbnailUrl,
                            width: 152,
                            height: 152,
                            memCacheWidth: 320,
                            memCacheHeight: 320,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'MIX',
                                style: t.monoFont(TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: t.primary,
                                  letterSpacing: 0.8,
                                )),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Mix de ${mix.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.headingFont(TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mix.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecommendationsCarousel(
    AppThemeTokens t,
    AudioController audio,
    List<TrackItem> recs,
  ) {
    final artRadius = (t.cardRadius * 0.95).clamp(10.0, 18.0);
    return SizedBox(
      height: 222,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: recs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final tr = recs[i];
          final alreadyInYo = audio.allTracks.any((x) => x.videoId == tr.videoId);
          return SizedBox(
            width: 152,
            child: TactileInteractive(
              pressedScale: 0.96,
              onLongPress: () => showTrackOptionsSheet(
                context,
                audio,
                tr,
                isEditableOverride: false,
              ),
              onTap: () async {
                await audio.previewTrack(tr);
                widget.onOpenPlayer();
              },
              builder: (_, pressed, hovered) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 152,
                    height: 152,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(artRadius),
                      border: Border.all(
                        color: hovered
                            ? t.secondary.withValues(alpha: 0.6)
                            : t.border.withValues(alpha: 0.8),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: pressed ? 0.25 : 0.38),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(artRadius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: tr.thumbnailUrl,
                            width: 152,
                            height: 152,
                            memCacheWidth: 320,
                            memCacheHeight: 320,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.72),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: alreadyInYo
                                    ? null
                                    : () async {
                                        final messenger = ScaffoldMessenger.of(context);
                                        final res = await audio.addTrackToYouTubePlaylist(
                                          tr,
                                          playlistId: DatabaseService.defaultPlaylistId,
                                        );
                                        final msg = res.added
                                            ? (res.error != null
                                                ? '${res.error}: "${tr.title}"'
                                                : 'Agregada "${tr.title}" a "Yo"')
                                            : res.alreadyExists
                                                ? 'Ya está en "Yo"'
                                                : 'Error: ${res.error ?? 'desconocido'}';
                                        messenger.showSnackBar(SnackBar(content: Text(msg)));
                                      },
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    alreadyInYo ? Icons.check_rounded : Icons.add_rounded,
                                    size: 18,
                                    color: alreadyInYo ? t.secondary : t.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    tr.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.headingFont(TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr.displayArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionHeader(
    AppThemeTokens t,
    String left,
    String right, {
    Widget? trailingAction,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            left,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
              letterSpacing: -0.2,
            )),
          ),
        ),
        if (trailingAction != null) ...[
          const SizedBox(width: 8),
          trailingAction,
        ] else if (right.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(
            right,
            style: t.monoFont(TextStyle(
              fontSize: 10.5,
              color: t.textMuted,
              letterSpacing: 0.6,
            )),
          ),
        ],
      ],
    );
  }

  Future<void> _showAllMixesSheet(
    BuildContext context,
    AudioController audio,
  ) async {
    final t = AppThemeTokens.of(context);
    final allMixes = await audio.loadAllArtistMixes();
    if (!context.mounted) return;
    final searchCtrl = TextEditingController();
    var query = '';

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = query.isEmpty
              ? allMixes
              : allMixes
                  .where((m) => m.artist.toLowerCase().contains(query))
                  .toList();

          return FractionallySizedBox(
            heightFactor: 0.82,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Mixes por artista',
                          style: t.headingFont(TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: t.textPrimary,
                          )),
                        ),
                        Text(
                          '${allMixes.length} artistas',
                          style: t.monoFont(TextStyle(
                            fontSize: 11,
                            color: t.textMuted,
                          )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchCtrl,
                      autofocus: true,
                      style: t.bodyFont(TextStyle(color: t.textPrimary, fontSize: 14)),
                      onChanged: (v) => setSheetState(() => query = v.trim().toLowerCase()),
                      decoration: InputDecoration(
                        hintText: 'Buscar artista en tu biblioteca...',
                        hintStyle: TextStyle(color: t.textMuted, fontSize: 13),
                        prefixIcon: Icon(Icons.search_rounded, color: t.textMuted, size: 19),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close_rounded, color: t.textMuted, size: 18),
                                onPressed: () {
                                  searchCtrl.clear();
                                  setSheetState(() => query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: t.bg,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 11),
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
                    const SizedBox(height: 10),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                'Sin artistas encontrados para "$query".',
                                style: t.bodyFont(TextStyle(color: t.textMuted, fontSize: 13)),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => Divider(color: t.border, height: 1),
                              itemBuilder: (_, i) {
                                final mix = filtered[i];
                                return ListTile(
                                  contentPadding:
                                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: CachedNetworkImage(
                                      imageUrl: mix.thumbnailUrl,
                                      width: 48,
                                      height: 48,
                                      memCacheWidth: 120,
                                      memCacheHeight: 120,
                                      fit: BoxFit.cover,
                                      errorWidget: (_, _, _) => Container(
                                        width: 48,
                                        height: 48,
                                        color: t.bg,
                                        child: Icon(Icons.person_rounded, color: t.textMuted),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    mix.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.headingFont(TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: t.textPrimary,
                                    )),
                                  ),
                                  subtitle: Text(
                                    mix.subtitle,
                                    style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                                  ),
                                  trailing: Icon(Icons.play_arrow_rounded, color: t.primary),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    audio.playFromList(mix.tracks, 0, isExternalContext: true);
                                    widget.onOpenPlayer();
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    searchCtrl.dispose();
  }
}

class _StaggeredEntrance extends StatefulWidget {
  final int delayMs;
  final Widget child;

  const _StaggeredEntrance({required this.delayMs, required this.child});

  @override
  State<_StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<_StaggeredEntrance> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return widget.child;
    final t = AppThemeTokens.of(context);
    final dur = t.motion.duration.inMilliseconds.clamp(150, 300);
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: Duration(milliseconds: dur),
      curve: t.motion.curve,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.04),
        duration: Duration(milliseconds: dur),
        curve: t.motion.curve,
        child: widget.child,
      ),
    );
  }

}
