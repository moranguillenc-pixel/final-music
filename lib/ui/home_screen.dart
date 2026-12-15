import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/audio_controller.dart';
import '../services/settings_controller.dart';
import '../theme/app_themes.dart';
import 'widgets/animated_eq_bars.dart';
import 'widgets/eq_sheet.dart';
import 'widgets/home_tab.dart';
import 'widgets/immersion_backdrop.dart';
import 'widgets/now_playing_panel.dart';
import 'widgets/playlist_panel.dart';
import 'widgets/queue_panel.dart';
import 'widgets/settings_screen.dart';
import 'widgets/theme_decorations.dart';
import 'widgets/wrapped_screen.dart';

class HomeScreen extends StatefulWidget {
  final AudioController audio;
  final ThemeController themeCtrl;
  final SettingsController settings;

  const HomeScreen({
    super.key,
    required this.audio,
    required this.themeCtrl,
    required this.settings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // 0: Inicio, 1: Playlist, 2: Reproductor, 3: Cola, 4: Ajustes
  int _mobileTab = 0;
  int _desktopPage = 0; // 0: Inicio, 1: Playlist, 2: Reproductor inmersivo, 3: Ajustes
  bool _showDesktopQueue = true;
  AppThemeId? _precachedThemeId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = AppThemeTokens.of(context);
    if (_precachedThemeId != t.id) {
      _precachedThemeId = t.id;
      for (final asset in t.galleryAssets) {
        precacheImage(ResizeImage(AssetImage(asset), width: 900), context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 960;

    return Scaffold(
      backgroundColor: t.bg,
      extendBodyBehindAppBar: false,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: t.surfaceLow.withValues(alpha: 0.88),
            border: Border(bottom: BorderSide(color: t.border.withValues(alpha: 0.65))),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                AnimatedBuilder(
                  animation: widget.audio,
                  builder: (_, _) => MicroEqualizer(
                    isPlaying: widget.audio.isPlaying,
                    color: t.primary,
                    width: 20,
                    height: 15,
                    barCount: 4,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  flex: 5,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'THE FINAL MUSIC',
                        maxLines: 1,
                        style: t.monoFont(TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                          letterSpacing: 1.1,
                        )),
                      ),
                    ),
                  ),
                ),
                if (isDesktop)
                  IconButton(
                    tooltip: _showDesktopQueue ? 'Ocultar cola' : 'Mostrar cola',
                    onPressed: () => setState(() => _showDesktopQueue = !_showDesktopQueue),
                    icon: Icon(
                      Icons.queue_music_rounded,
                      color: _showDesktopQueue ? t.primary : t.textMuted,
                      size: 20,
                    ),
                  ),
                IconButton(
                  tooltip: 'Tu Wrapped (Estadísticas)',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  padding: EdgeInsets.zero,
                  onPressed: () => openWrappedScreen(context, widget.audio.db),
                  icon: Icon(Icons.auto_awesome_rounded, color: t.secondary, size: 19),
                ),
                const SizedBox(width: 4),
                Flexible(
                  flex: 4,
                  fit: FlexFit.loose,
                  child: _buildThemeSelector(t),
                ),
              ],
            ),
          ),
        ),
      ),
      body: ImmersionBackdrop(
        tokens: t,
        settings: widget.settings,
        audio: widget.audio,
        child: Column(
          children: [
            AnimatedBuilder(
              animation: widget.audio,
              builder: (_, _) => widget.audio.remoteHandoff != null
                  ? _buildHandoffBanner(t)
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: KeyedSubtree(
                  key: ValueKey(t.id),
                  child: isDesktop ? _buildDesktopBody(t, width) : _buildMobileBody(t),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isDesktop ? null : _buildMobileBottomBar(t),
    );
  }

  Widget _buildHandoffBanner(AppThemeTokens t) {
    final remote = widget.audio.remoteHandoff!;
    return InkWell(
      onTap: () {
        widget.audio.resumeFromRemoteHandoff();
        setState(() {
          _mobileTab = 2;
          _desktopPage = 2;
        });
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: t.primary.withValues(alpha: 0.14),
          border: Border(bottom: BorderSide(color: t.primary.withValues(alpha: 0.4))),
        ),
        child: Row(
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: t.primary,
                foregroundColor: t.bg,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                widget.audio.resumeFromRemoteHandoff();
                setState(() {
                  _mobileTab = 2;
                  _desktopPage = 2;
                });
              },
              icon: const Icon(Icons.devices_rounded, size: 14),
              label: const Text('Continuar', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Desde ${remote.deviceName}: ${remote.title} (${remote.formattedPos})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodyFont(TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                )),
              ),
            ),
            IconButton(
              padding: const EdgeInsets.only(left: 4),
              constraints: const BoxConstraints(),
              icon: Icon(Icons.close_rounded, size: 16, color: t.textMuted),
              onPressed: widget.audio.dismissHandoff,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeSelector(AppThemeTokens t) {
    return PopupMenuButton<AppThemeId>(
      tooltip: 'Cambiar tema visual',
      color: t.surface,
      onSelected: widget.themeCtrl.setTheme,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: t.shape != ThemeShape.rounded
            ? ShapeDecoration(
                color: t.surface,
                shape: themedShapeBorder(
                  t,
                  cut: 7,
                  side: BorderSide(color: t.border),
                ),
              )
            : BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(t.cardRadius),
                border: Border.all(color: t.border),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: t.primary, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  t.name,
                  maxLines: 1,
                  style: t.bodyFont(TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  )),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more_rounded, size: 16, color: t.textMuted),
          ],
        ),
      ),
      itemBuilder: (_) => AppThemeId.values.map((id) {
        final theme = appThemes[id]!;
        return PopupMenuItem(
          value: id,
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: theme.primary, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(theme.name, style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600)),
                  Text(theme.subtitle, style: TextStyle(color: t.textMuted, fontSize: 11)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDesktopBody(AppThemeTokens t, double width) {
    final isEditorial = t.archetype == ThemeArchetype.editorialNoir;
    final compactDesktop = width < 1180;
    final sidebarWidth = compactDesktop ? 185.0 : 210.0;
    final queueWidth = compactDesktop ? 250.0 : 285.0;

    final centerContent = IndexedStack(
      index: _desktopPage,
      children: [
        HomeTab(
          audio: widget.audio,
          onOpenPlaylist: () => setState(() => _desktopPage = 1),
          onOpenPlayer: () => setState(() => _desktopPage = 2),
        ),
        AnimatedBuilder(
          animation: widget.audio,
          builder: (_, _) => PlaylistPanel(
            audio: widget.audio,
            onTrackSelected: () => setState(() => _desktopPage = 2),
          ),
        ),
        AnimatedBuilder(
          animation: widget.audio,
          builder: (_, _) => NowPlayingPanel(audio: widget.audio),
        ),
        SettingsScreen(
          audio: widget.audio,
          themeCtrl: widget.themeCtrl,
          settings: widget.settings,
        ),
      ],
    );

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              if (!isEditorial) ...[
                _buildDesktopSidebar(t, sidebarWidth),
                VerticalDivider(width: 1, color: t.border),
              ],
              Expanded(
                child: Column(
                  children: [
                    if (isEditorial) _buildEditorialTopNav(t),
                    Expanded(child: centerContent),
                  ],
                ),
              ),
              if (_showDesktopQueue) ...[
                VerticalDivider(width: 1, color: t.border),
                SizedBox(
                  width: queueWidth,
                  child: AnimatedBuilder(
                    animation: widget.audio,
                    builder: (_, _) => QueuePanel(audio: widget.audio),
                  ),
                ),
              ],
            ],
          ),
        ),
        AnimatedBuilder(
          animation: widget.audio,
          builder: (_, _) => _buildDesktopBottomPlayer(t),
        ),
      ],
    );
  }

  Widget _buildDesktopSidebar(AppThemeTokens t, double sidebarWidth) {
    Widget navTile(int idx, IconData icon, String label) {
      final active = _desktopPage == idx;
      return InkWell(
        onTap: () => setState(() => _desktopPage = idx),
        borderRadius: BorderRadius.circular(t.cardRadius),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active ? t.surfaceHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(t.cardRadius),
            border: active
                ? Border(left: BorderSide(color: t.primary, width: 3))
                : null,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: active ? t.primary : t.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: t.bodyFont(TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? t.textPrimary : t.textMuted,
                  )),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: sidebarWidth,
      color: t.surfaceLow,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        children: [
          navTile(0, Icons.home_rounded, 'Inicio'),
          navTile(1, Icons.queue_music_rounded, 'Playlist "Yo"'),
          navTile(2, Icons.play_circle_fill_rounded, 'Reproductor'),
          navTile(3, Icons.settings_rounded, 'Configuración'),
          const Spacer(),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(t.cardRadius),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.name, style: t.headingFont(TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: t.secondary))),
                const SizedBox(height: 2),
                Text(t.subtitle, style: t.bodyFont(TextStyle(fontSize: 10.5, color: t.textMuted))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialTopNav(AppThemeTokens t) {
    Widget tab(int idx, String label) {
      final active = _desktopPage == idx;
      return InkWell(
        onTap: () => setState(() => _desktopPage = idx),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            label,
            style: t.headingFont(TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? t.primary : t.textMuted,
              letterSpacing: 1.1,
            )),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.surfaceLow,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          tab(0, 'INICIO'),
          tab(1, 'PLAYLIST "YO"'),
          tab(2, 'REPRODUCTOR'),
          tab(3, 'AJUSTES'),
        ],
      ),
    );
  }

  Widget _buildDesktopBottomPlayer(AppThemeTokens t) {
    final audio = widget.audio;
    final track = audio.currentTrack;

    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutCubic,
              child: track == null
                  ? Text(
                      'Sin pista activa',
                      key: const ValueKey('empty_track'),
                      style: TextStyle(color: t.textMuted, fontSize: 12),
                    )
                  : InkWell(
                      key: ValueKey(track.videoId),
                      onTap: () => setState(() => _desktopPage = 2),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(t.cardRadius * 0.5),
                            child: CachedNetworkImage(
                              imageUrl: track.thumbnailUrl,
                              width: 46,
                              height: 46,
                              memCacheWidth: 96,
                              memCacheHeight: 96,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (audio.isPlaying) ...[
                                      MicroEqualizer(
                                        isPlaying: audio.isPlaying,
                                        color: t.primary,
                                        width: 12,
                                        height: 10,
                                        barCount: 3,
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    Expanded(
                                      child: Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.bodyFont(TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: t.textPrimary)),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  track.displayArtist,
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
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      iconSize: 18,
                      onPressed: audio.shuffleQueue,
                      icon: Icon(Icons.shuffle_rounded, color: t.textMuted),
                    ),
                    IconButton(
                      iconSize: 24,
                      onPressed: audio.previous,
                      icon: Icon(Icons.skip_previous_rounded, color: t.textPrimary),
                    ),
                    IconButton(
                      iconSize: 32,
                      onPressed: track == null ? () => audio.playAt(0) : audio.togglePlayPause,
                      icon: AnimatedPlayPauseIcon(
                        isPlaying: audio.isPlaying,
                        color: t.primary,
                        size: 30,
                      ),
                    ),
                    IconButton(
                      iconSize: 24,
                      onPressed: audio.next,
                      icon: Icon(Icons.skip_next_rounded, color: t.textPrimary),
                    ),
                  ],
                ),
                ValueListenableBuilder<Duration>(
                  valueListenable: audio.positionNotifier,
                  builder: (_, pos, _) {
                    final maxMs = audio.duration.inMilliseconds > 0
                        ? audio.duration.inMilliseconds.toDouble()
                        : 1.0;
                    final valMs = pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();
                    return SizedBox(
                      height: 14,
                      width: 420,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: valMs,
                          max: maxMs,
                          activeColor: t.primary,
                          inactiveColor: t.surfaceHigh,
                          onChanged: (v) => audio.seek(Duration(milliseconds: v.round())),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Row(
            children: [
              Text(
                audio.activeCodec,
                style: t.monoFont(TextStyle(fontSize: 10.5, color: t.secondary)),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Ecualizador',
                onPressed: () => showEqualizerSheet(context, audio),
                icon: Icon(Icons.graphic_eq_rounded, size: 20, color: audio.eqEnabled ? t.primary : t.textMuted),
              ),
              IconButton(
                tooltip: 'Pantalla Inmersiva & Letras',
                onPressed: () => setState(() => _desktopPage = _desktopPage == 2 ? 0 : 2),
                icon: Icon(Icons.fullscreen_rounded, size: 22, color: _desktopPage == 2 ? t.primary : t.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileBody(AppThemeTokens t) {
    return Column(
      children: [
        Expanded(
          child: IndexedStack(
            index: _mobileTab,
            children: [
              HomeTab(
                audio: widget.audio,
                onOpenPlaylist: () => setState(() => _mobileTab = 1),
                onOpenPlayer: () => setState(() => _mobileTab = 2),
              ),
              AnimatedBuilder(
                animation: widget.audio,
                builder: (_, _) => PlaylistPanel(
                  audio: widget.audio,
                  onTrackSelected: () => setState(() => _mobileTab = 2),
                ),
              ),
              AnimatedBuilder(
                animation: widget.audio,
                builder: (_, _) => NowPlayingPanel(audio: widget.audio),
              ),
              AnimatedBuilder(
                animation: widget.audio,
                builder: (_, _) => QueuePanel(audio: widget.audio),
              ),
              SettingsScreen(
                audio: widget.audio,
                themeCtrl: widget.themeCtrl,
                settings: widget.settings,
              ),
            ],
          ),
        ),
        if (_mobileTab != 2)
          AnimatedBuilder(
            animation: widget.audio,
            builder: (_, _) {
              final track = widget.audio.currentTrack;
              if (track == null) return const SizedBox.shrink();
              return GestureDetector(
                onTap: () => _openFullPlayer(context, t),
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) < -180) {
                    _openFullPlayer(context, t);
                  }
                },
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  decoration: BoxDecoration(
                    color: t.surface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: t.primary.withValues(alpha: 0.42),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.42),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Live top progress line
                      ValueListenableBuilder<Duration>(
                        valueListenable: widget.audio.positionNotifier,
                        builder: (_, pos, _) {
                          final totalMs = widget.audio.duration.inMilliseconds;
                          final frac = totalMs > 0
                              ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
                              : 0.0;
                          return LinearProgressIndicator(
                            value: frac,
                            minHeight: 2.2,
                            backgroundColor: t.textMuted.withValues(alpha: 0.16),
                            valueColor: AlwaysStoppedAnimation<Color>(t.primary),
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          switchInCurve: Curves.easeOutCubic,
                          child: Row(
                            key: ValueKey(track.videoId),
                            children: [
                              Hero(
                                tag: 'cover_${track.videoId}',
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: () {
                                    final customPath = widget.settings
                                        .customArtForTrack(track.videoId);
                                    if (customPath != null &&
                                        File(customPath).existsSync()) {
                                      return Image.file(
                                        File(customPath),
                                        width: 42,
                                        height: 42,
                                        cacheWidth: 96,
                                        fit: BoxFit.cover,
                                        alignment: const Alignment(0, -0.35),
                                      );
                                    }
                                    return CachedNetworkImage(
                                      imageUrl: track.thumbnailUrl,
                                      width: 42,
                                      height: 42,
                                      memCacheWidth: 96,
                                      memCacheHeight: 96,
                                      fit: BoxFit.cover,
                                    );
                                  }(),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (widget.audio.isPlaying) ...[
                                          MicroEqualizer(
                                            isPlaying: widget.audio.isPlaying,
                                            color: t.primary,
                                            width: 12,
                                            height: 10,
                                            barCount: 3,
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Hero(
                                            tag: 'title_${track.videoId}',
                                            child: Material(
                                              type: MaterialType.transparency,
                                              child: Text(
                                                track.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: t.bodyFont(TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: t.textPrimary,
                                                )),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      track.displayArtist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.bodyFont(TextStyle(fontSize: 11, color: t.textMuted)),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: widget.audio.togglePlayPause,
                                icon: AnimatedPlayPauseIcon(
                                  isPlaying: widget.audio.isPlaying,
                                  color: t.primary,
                                  size: 26,
                                ),
                              ),
                              IconButton(
                                onPressed: widget.audio.next,
                                icon: Icon(Icons.skip_next_rounded, color: t.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  void _openFullPlayer(BuildContext context, AppThemeTokens t) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, anim, _) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          child: Scaffold(
            backgroundColor: t.bg,
            appBar: AppBar(
              backgroundColor: t.surfaceLow,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: t.textPrimary, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Text(
                'REPRODUCTOR',
                style: t.monoFont(TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 1.4,
                  color: t.textMuted,
                )),
              ),
              centerTitle: true,
            ),
            body: AnimatedBuilder(
              animation: widget.audio,
              builder: (_, _) => NowPlayingPanel(
                audio: widget.audio,
                enableHero: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar(AppThemeTokens t) {
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? t.primary : t.textMuted,
            overflow: TextOverflow.ellipsis,
          );
        }),
      ),
      child: NavigationBar(
        backgroundColor: t.surfaceLow.withValues(alpha: 0.90),
        indicatorColor: t.primary.withValues(alpha: 0.22),
        indicatorShape: t.shape != ThemeShape.rounded
            ? themedShapeBorder(t, cut: 8)
            : null,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: _mobileTab,
        onDestinationSelected: (i) => setState(() => _mobileTab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.queue_music_rounded), label: 'Playlist'),
          NavigationDestination(icon: Icon(Icons.play_circle_fill_rounded), label: 'Player'),
          NavigationDestination(icon: Icon(Icons.playlist_play_rounded), label: 'Cola'),
          NavigationDestination(icon: Icon(Icons.settings_rounded), label: 'Ajustes'),
        ],
      ),
    );
  }
}
