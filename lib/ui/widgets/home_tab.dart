import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';
import 'animated_eq_bars.dart';
import 'tactile_interactive.dart';
import 'theme_decorations.dart';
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
        title: 'Playlists',
        subtitle: '${audio.allTracks.length} canciones',
        accent: t.primary,
        onTap: widget.onOpenPlaylist,
      ),
      _QuickItem(
        icon: Icons.auto_awesome_rounded,
        code: 'CH-02',
        title: 'Carlitos Mix',
        subtitle: 'Wrapped y Top 5',
        accent: t.secondary,
        onTap: () => openWrappedScreen(context, audio.db),
      ),
      _QuickItem(
        icon: Icons.offline_pin_rounded,
        code: 'CH-03',
        title: 'Modo Viaje',
        subtitle: '$offlineCount descargadas',
        accent: t.primary,
        onTap: () => audio.downloadNextForTravel(count: 25),
      ),
      _QuickItem(
        icon: Icons.shuffle_rounded,
        code: 'CH-04',
        title: 'Mezcla Rápida',
        subtitle: 'Cola visible al azar',
        accent: t.secondary,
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
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          _StaggeredEntrance(
            delayMs: 0,
            child: AnimatedBuilder(
              animation: audio,
              builder: (_, _) => _buildHeroBanner(t, audio),
            ),
          ),
          const SizedBox(height: 22),
          _StaggeredEntrance(
            delayMs: 60,
            child: _sectionHeader(t, 'ACCESOS RÁPIDOS', '${audio.allTracks.length} TEMAS'),
          ),
          const SizedBox(height: 10),
          _StaggeredEntrance(
            delayMs: 110,
            child: _buildQuickAccessSection(t, quickItems),
          ),
          AnimatedBuilder(
            animation: audio,
            builder: (_, _) {
              final rec = audio.cachedRecent;
              final tp = audio.cachedTop;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rec.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _sectionHeader(t, 'ESCUCHADAS RECIENTEMENTE', 'HISTORIAL'),
                    const SizedBox(height: 10),
                    _buildTrackCarousel(t, audio, rec),
                  ],
                  if (tp.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _sectionHeader(t, 'TUS MÁS ESCUCHADAS', 'TOP REAL'),
                    const SizedBox(height: 10),
                    _buildTrackCarousel(t, audio, tp),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(AppThemeTokens t, AudioController audio) {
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
    switch (t.archetype) {
      case ThemeArchetype.tacticalHud:
        return Column(
          children: [
            _quickTile(t, items.first, highlighted: true, dense: false),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 1; i < items.length; i++) ...[
                  if (i > 1) const SizedBox(width: 10),
                  Expanded(child: _quickTile(t, items[i], dense: true)),
                ],
              ],
            ),
          ],
        );

      case ThemeArchetype.comicPanel:
        return SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 196,
              child: _quickTile(t, items[i]),
            ),
          ),
        );

      case ThemeArchetype.editorialNoir:
        return Column(
          children: [
            for (var i = 0; i < items.length; i++) _editorialRow(t, items[i]),
          ],
        );

      case ThemeArchetype.analogField:
        return Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _analogRow(t, items[i]),
            ],
          ],
        );

      case ThemeArchetype.atmosphericMinimal:
      case ThemeArchetype.energyAura:
      case ThemeArchetype.glass:
      case ThemeArchetype.swiss:
        final isWide = MediaQuery.sizeOf(context).width >= 680;
        if (isWide) {
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _quickTile(t, items[i])),
              ],
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: _quickTile(t, items[0])),
                const SizedBox(width: 10),
                Expanded(child: _quickTile(t, items[1])),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _quickTile(t, items[2])),
                const SizedBox(width: 10),
                Expanded(child: _quickTile(t, items[3])),
              ],
            ),
          ],
        );
    }
  }

  Widget _quickTile(
    AppThemeTokens t,
    _QuickItem item, {
    bool highlighted = false,
    bool dense = false,
  }) {
    final isEnergy = t.archetype == ThemeArchetype.energyAura;
    return TactileInteractive(
      onTap: item.onTap,
      builder: (_, pressed, hovered) => wrapArchetypeSurface(
        t,
        hovered: hovered,
        child: wrapThemeShape(
          t,
          cut: 10,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: EdgeInsets.symmetric(
              horizontal: dense ? 10 : 12,
              vertical: dense ? 10 : 11,
            ),
            decoration: themedCardDecoration(
              t,
              highlighted: highlighted,
              pressed: pressed,
              hovered: hovered,
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(dense ? 6 : 8),
                  decoration: BoxDecoration(
                    color: item.accent.withValues(alpha: isEnergy ? 0.22 : 0.14),
                    shape: isEnergy ? BoxShape.circle : BoxShape.rectangle,
                    borderRadius: isEnergy
                        ? null
                        : BorderRadius.circular(t.cardRadius * 0.65),
                    boxShadow: isEnergy
                        ? [
                            BoxShadow(
                              color: item.accent.withValues(alpha: hovered ? 0.5 : 0.28),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(item.icon, color: item.accent, size: dense ? 17 : 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.headingFont(TextStyle(
                          fontSize: dense ? 12.5 : 13.5,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        )),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyFont(TextStyle(fontSize: 11, color: t.textMuted)),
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
  }

  Widget _editorialRow(AppThemeTokens t, _QuickItem item) {
    return TactileInteractive(
      onTap: item.onTap,
      builder: (_, _, hovered) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        decoration: BoxDecoration(
          color: hovered ? t.surfaceLow : Colors.transparent,
          border: Border(bottom: BorderSide(color: t.border, width: 0.5)),
        ),
        child: Row(
          children: [
            Icon(item.icon, size: 18, color: item.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.headingFont(TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                )),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              item.subtitle,
              style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 16, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _analogRow(AppThemeTokens t, _QuickItem item) {
    return TactileInteractive(
      onTap: item.onTap,
      builder: (_, pressed, hovered) => wrapArchetypeSurface(
        t,
        hovered: hovered,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: themedCardDecoration(t, pressed: pressed, hovered: hovered),
          child: Row(
            children: [
              Text(
                item.code,
                style: t.monoFont(TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: item.accent,
                )),
              ),
              const SizedBox(width: 10),
              Icon(item.icon, size: 17, color: t.textPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.headingFont(TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  )),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                item.subtitle,
                style: t.monoFont(TextStyle(fontSize: 10.5, color: t.textMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackCarousel(
    AppThemeTokens t,
    AudioController audio,
    List<WrappedSongStat> items,
  ) {
    return SizedBox(
      height: 174,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final item = items[i];
          return SizedBox(
            width: 136,
            child: TactileInteractive(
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
              builder: (_, pressed, hovered) => wrapThemeShape(
                t,
                cut: 10,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: themedCardDecoration(t, pressed: pressed, hovered: hovered),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(t.cardRadius * 0.6),
                        child: CachedNetworkImage(
                          imageUrl: item.thumbnailUrl,
                          width: 116,
                          height: 102,
                          memCacheWidth: 240,
                          memCacheHeight: 240,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyFont(TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        )),
                      ),
                      Text(
                        item.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyFont(TextStyle(fontSize: 11, color: t.textMuted)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionHeader(AppThemeTokens t, String left, String right) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            left,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
              letterSpacing: 0.7,
            )),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          right,
          style: t.monoFont(TextStyle(
            fontSize: 10.5,
            color: t.textMuted,
            letterSpacing: 1.0,
          )),
        ),
      ],
    );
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
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.04),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
