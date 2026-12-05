import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/database_service.dart';
import '../../theme/app_themes.dart';

Future<void> openWrappedScreen(BuildContext context, DatabaseService db) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => WrappedScreen(db: db)),
  );
}

class WrappedScreen extends StatefulWidget {
  final DatabaseService db;

  const WrappedScreen({super.key, required this.db});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> {
  final PageController _pageCtrl = PageController();
  int _page = 0;
  WrappedStats? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await widget.db.getWrappedStats();
    if (mounted) {
      setState(() {
        _stats = s;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: t.primary))
            : _stats == null || _stats!.totalPlays == 0
                ? _buildEmptyState(t)
                : _buildStories(t, _stats!),
      ),
    );
  }

  Widget _buildEmptyState(AppThemeTokens t) {
    return Stack(
      children: [
        Positioned(
          top: 12,
          right: 12,
          child: IconButton(
            icon: Icon(Icons.close_rounded, color: t.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, size: 64, color: t.primary),
                const SizedBox(height: 16),
                Text(
                  'Tu Wrapped se está cocinando',
                  textAlign: TextAlign.center,
                  style: t.headingFont(TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  )),
                ),
                const SizedBox(height: 10),
                Text(
                  'Escucha algunas canciones en tu app (en PC o Android) y aquí verás tus minutos totales, tu Top 5 canciones, Top Artistas y tu vibra musical.',
                  textAlign: TextAlign.center,
                  style: t.bodyFont(TextStyle(fontSize: 14, color: t.textMuted)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStories(AppThemeTokens t, WrappedStats stats) {
    final slides = [
      _buildMinutesSlide(t, stats),
      if (stats.topSongs.isNotEmpty) _buildTopSongSlide(t, stats.topSongs.first),
      _buildTopSongsListSlide(t, stats),
      _buildTopArtistsSlide(t, stats),
    ];

    return Column(
      children: [
        // Story progress indicators + close button
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: List.generate(slides.length, (i) {
                    return Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 3.5,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i <= _page ? t.primary : t.surfaceHigh,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(Icons.close_rounded, color: t.textPrimary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView(
            controller: _pageCtrl,
            onPageChanged: (i) => setState(() => _page = i),
            children: slides,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _page > 0
                    ? () => _pageCtrl.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        )
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Anterior'),
              ),
              Text(
                '${_page + 1} / ${slides.length}',
                style: t.monoFont(TextStyle(fontSize: 12, color: t.textMuted)),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.bg,
                ),
                onPressed: _page < slides.length - 1
                    ? () => _pageCtrl.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        )
                    : () => Navigator.pop(context),
                icon: Icon(_page < slides.length - 1
                    ? Icons.chevron_right_rounded
                    : Icons.check_rounded),
                label: Text(_page < slides.length - 1 ? 'Siguiente' : 'Listo'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMinutesSlide(AppThemeTokens t, WrappedStats stats) {
    return Container(
      margin: const EdgeInsets.all(18),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.primary.withValues(alpha: 0.25), t.surface, t.bg],
        ),
        borderRadius: BorderRadius.circular(t.cardRadius * 1.6),
        border: Border.all(color: t.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'CARLITOS WRAPPED',
            style: t.monoFont(TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.secondary,
              letterSpacing: 2,
            )),
          ),
          const SizedBox(height: 24),
          Text(
            '${stats.totalMinutes}',
            style: t.headingFont(TextStyle(
              fontSize: 72,
              fontWeight: FontWeight.w800,
              color: t.primary,
              height: 1,
            )),
          ),
          const SizedBox(height: 8),
          Text(
            'minutos escuchando música',
            style: t.headingFont(TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              _statChip(t, '${stats.totalPlays}', 'Reproducciones'),
              _statChip(t, '${stats.uniqueTracks}', 'Canciones distintas'),
              _statChip(t, stats.peakPeriodLabel, 'Tu horario top'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopSongSlide(AppThemeTokens t, WrappedSongStat top) {
    return Container(
      margin: const EdgeInsets.all(18),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.secondary.withValues(alpha: 0.22), t.surface, t.bg],
        ),
        borderRadius: BorderRadius.circular(t.cardRadius * 1.6),
        border: Border.all(color: t.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'TU CANCIÓN #1',
            style: t.monoFont(TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.primary,
              letterSpacing: 2,
            )),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(t.cardRadius * 1.4),
            child: CachedNetworkImage(
              imageUrl: top.thumbnailUrl,
              width: 210,
              height: 210,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            top.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.headingFont(TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 6),
          Text(
            top.artist,
            style: t.bodyFont(TextStyle(fontSize: 15, color: t.textMuted)),
          ),
          const SizedBox(height: 16),
          Text(
            '${top.plays} veces • ${top.minutes} min',
            style: t.monoFont(TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: t.secondary,
            )),
          ),
        ],
      ),
    );
  }

  Widget _buildTopSongsListSlide(AppThemeTokens t, WrappedStats stats) {
    return Container(
      margin: const EdgeInsets.all(18),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius * 1.6),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOP 5 CANCIONES',
            style: t.monoFont(TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.primary,
              letterSpacing: 1.8,
            )),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.separated(
              itemCount: stats.topSongs.length,
              separatorBuilder: (_, _) => Divider(color: t.border, height: 14),
              itemBuilder: (_, i) {
                final s = stats.topSongs[i];
                return Row(
                  children: [
                    Text(
                      '#${i + 1}',
                      style: t.monoFont(TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: i == 0 ? t.primary : t.textMuted,
                      )),
                    ),
                    const SizedBox(width: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: s.thumbnailUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyFont(TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: t.textPrimary,
                            )),
                          ),
                          Text(
                            '${s.artist} • ${s.plays}x (${s.minutes} min)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopArtistsSlide(AppThemeTokens t, WrappedStats stats) {
    return Container(
      margin: const EdgeInsets.all(18),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius * 1.6),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOP ARTISTAS',
            style: t.monoFont(TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: t.secondary,
              letterSpacing: 1.8,
            )),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: stats.topArtists.isEmpty
                ? Center(
                    child: Text(
                      'Reproduce unas cuantas pistas más para detectar tus artistas favoritos',
                      textAlign: TextAlign.center,
                      style: t.bodyFont(TextStyle(color: t.textMuted)),
                    ),
                  )
                : ListView.separated(
                    itemCount: stats.topArtists.length,
                    separatorBuilder: (_, _) => Divider(color: t.border, height: 16),
                    itemBuilder: (_, i) {
                      final a = stats.topArtists[i];
                      return Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: i == 0 ? t.primary : t.surfaceHigh,
                            foregroundColor: i == 0 ? t.bg : t.textPrimary,
                            child: Text('${i + 1}'),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              a.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.headingFont(TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
                              )),
                            ),
                          ),
                          Text(
                            '${a.minutes} min',
                            style: t.monoFont(TextStyle(fontSize: 12.5, color: t.secondary)),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(AppThemeTokens t, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: t.monoFont(TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: t.textPrimary,
            )),
          ),
          const SizedBox(height: 2),
          Text(label, style: t.bodyFont(TextStyle(fontSize: 11, color: t.textMuted))),
        ],
      ),
    );
  }
}
