import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../services/audio_controller.dart';
import '../../services/lyrics_service.dart';
import '../../theme/app_themes.dart';
import 'constellation_lyrics_view.dart';

class LyricsView extends StatefulWidget {
  final AudioController audio;

  const LyricsView({super.key, required this.audio});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<int> _activeIdxNotifier = ValueNotifier<int>(-1);
  final ValueNotifier<double> _verseProgressNotifier = ValueNotifier<double>(0.0);
  List<GlobalKey> _lineKeys = const [];
  int _lastActive = -1;
  String? _lastTrackId;
  bool _lastShowTranslation = false;
  bool _constellationMode = true;
  DateTime _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
  bool _plainPostFrameScheduled = false;
  double _pendingPlainProgress = 0.0;

  @override
  void initState() {
    super.initState();
    widget.audio.positionNotifier.addListener(_onPositionTick);
    _onPositionTick();
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      oldWidget.audio.positionNotifier.removeListener(_onPositionTick);
      widget.audio.positionNotifier.addListener(_onPositionTick);
    }
    _onPositionTick();
  }

  @override
  void dispose() {
    widget.audio.positionNotifier.removeListener(_onPositionTick);
    _activeIdxNotifier.dispose();
    _verseProgressNotifier.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onPositionTick() {
    final audio = widget.audio;
    final lines = audio.lyrics;
    final pos = audio.positionNotifier.value;
    final shiftedMs = pos.inMilliseconds + audio.lyricsOffsetMs;
    final effectivePos = Duration(milliseconds: shiftedMs < 0 ? 0 : shiftedMs);
    final syncedIdx = _findActiveIndex(effectivePos);

    final recentlyScrolled = DateTime.now().difference(_lastManualScroll) <
        const Duration(seconds: 4);

    if (syncedIdx >= 0) {
      if (_activeIdxNotifier.value != syncedIdx) {
        _activeIdxNotifier.value = syncedIdx;
      }

      // Compute progressive 0.0 -> 1.0 sweep within the active verse
      if (_constellationMode && syncedIdx < lines.length) {
        final startMs = lines[syncedIdx].timestamp.inMilliseconds;
        final rawEndMs = (syncedIdx + 1 < lines.length)
            ? lines[syncedIdx + 1].timestamp.inMilliseconds
            : startMs + 4200;
        final spanMs = (rawEndMs - startMs).clamp(1200, 6800);
        final nextProgress =
            ((effectivePos.inMilliseconds - startMs) / spanMs).clamp(0.0, 1.0);
        if ((nextProgress - _verseProgressNotifier.value).abs() > 0.015 ||
            nextProgress == 0.0 ||
            nextProgress == 1.0) {
          _verseProgressNotifier.value = nextProgress;
        }
      }

      if (!_constellationMode && !recentlyScrolled && syncedIdx != _lastActive) {
        _lastActive = syncedIdx;
        _scrollToLine(syncedIdx);
      }
    } else if (lines.isNotEmpty && !audio.isLoadingLyrics) {
      final totalDuration = audio.duration > Duration.zero
          ? audio.duration
          : Duration(seconds: audio.currentTrack?.durationSeconds ?? 0);
      if (totalDuration > Duration.zero) {
        final songProgress =
            (pos.inMilliseconds / totalDuration.inMilliseconds).clamp(0.0, 1.0);
        if (_constellationMode) {
          // Proportional verse + star-by-star progression for unsynced lyrics
          final scaled = songProgress * lines.length;
          final estIdx = scaled.floor().clamp(0, lines.length - 1);
          final estIntra = (scaled - estIdx).clamp(0.0, 1.0);
          if (_activeIdxNotifier.value != estIdx) {
            _activeIdxNotifier.value = estIdx;
          }
          if ((estIntra - _verseProgressNotifier.value).abs() > 0.015) {
            _verseProgressNotifier.value = estIntra;
          }
        } else {
          if (_activeIdxNotifier.value != -1) {
            _activeIdxNotifier.value = -1;
          }
          if (!recentlyScrolled) {
            _schedulePlainAutoScroll(songProgress);
          }
        }
      }
    } else {
      if (_activeIdxNotifier.value != -1) {
        _activeIdxNotifier.value = -1;
      }
    }
  }

  void _syncLineKeys(String? trackId, int count, bool showTranslation) {
    if (trackId != _lastTrackId || _lineKeys.length != count) {
      _lastTrackId = trackId;
      _lastActive = -1;
      _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
      _lineKeys = List.generate(count, (_) => GlobalKey());
    }
    if (_lastShowTranslation != showTranslation) {
      _lastShowTranslation = showTranslation;
      _lastActive = -1;
    }
  }

  void _schedulePlainAutoScroll(double progress) {
    _pendingPlainProgress = progress.clamp(0.0, 1.0);
    if (_plainPostFrameScheduled) return;
    _plainPostFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _plainPostFrameScheduled = false;
      if (!mounted || !_scrollCtrl.hasClients) return;
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      if (maxExtent <= 0) return;

      final paused = DateTime.now().difference(_lastManualScroll) <
          const Duration(seconds: 4);
      if (paused) return;

      final targetOffset =
          (_pendingPlainProgress * maxExtent).clamp(0.0, maxExtent);
      final diff = (targetOffset - _scrollCtrl.offset).abs();

      if (diff >= 1.5) {
        if (diff > 60.0) {
          _scrollCtrl.animateTo(
            targetOffset,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        } else {
          _scrollCtrl.animateTo(
            targetOffset,
            duration: const Duration(milliseconds: 220),
            curve: Curves.linear,
          );
        }
      }
    });
  }

  void _scrollToLine(int index) {
    if (index < 0 || index >= _lineKeys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index >= _lineKeys.length) return;
      final ctx = _lineKeys[index].currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    });
  }

  int _findActiveIndex(Duration pos) {
    final lines = widget.audio.lyrics;
    if (lines.isEmpty) return -1;
    // Plain lyrics have all timestamps == Duration.zero -> handled by proportional auto-scroll
    final hasTimestamps = lines.any((l) => l.timestamp > Duration.zero);
    if (!hasTimestamps) return -1;

    var active = 0;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= pos) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _jumpToSyncedLine(AudioController audio, int index) {
    if (index < 0 || index >= audio.lyrics.length) return;
    _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
    _lastActive = index;
    _activeIdxNotifier.value = index;
    final line = audio.lyrics[index];
    final targetMs = line.timestamp.inMilliseconds - audio.lyricsOffsetMs;
    audio.seek(Duration(milliseconds: targetMs < 0 ? 0 : targetMs));
    if (!_constellationMode) {
      _scrollToLine(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final currentId = audio.currentTrack?.videoId;
    _syncLineKeys(currentId, audio.lyrics.length, audio.showSpanishTranslation);

    return ValueListenableBuilder<int>(
      valueListenable: _activeIdxNotifier,
      builder: (context, activeIdx, _) {
        final hasTimestamps =
            audio.lyrics.any((l) => l.timestamp > Duration.zero);
        final isSynced = hasTimestamps && activeIdx >= 0;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() {
                        _constellationMode = !_constellationMode;
                        if (!_constellationMode && activeIdx >= 0) {
                          _lastActive = activeIdx;
                          _scrollToLine(activeIdx);
                        }
                      });
                    },
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _constellationMode
                            ? t.primary.withValues(alpha: 0.2)
                            : t.surface.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _constellationMode ? t.primary : t.border,
                        ),
                      ),
                      child: Text(
                        _constellationMode ? '✦ Constelación' : '≡ Lista',
                        style: t.monoFont(TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _constellationMode ? t.primary : t.textPrimary,
                          letterSpacing: 0.4,
                        )),
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showManualLyricsPicker(context, t, audio),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: t.surface.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.manage_search_rounded, size: 14, color: t.secondary),
                          const SizedBox(width: 4),
                          Text(
                            'Elegir',
                            style: t.bodyFont(TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: t.textPrimary,
                            )),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Tooltip(
                    message: 'Rebuscar letra (limpiar caché)',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: audio.isLoadingLyrics
                          ? null
                          : audio.reloadCurrentLyrics,
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Icon(
                          Icons.refresh_rounded,
                          size: 16,
                          color: t.textMuted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                    selected: audio.showSpanishTranslation,
                    onSelected: (_) => audio.toggleSpanishTranslation(),
                    selectedColor: t.primary.withValues(alpha: 0.2),
                    backgroundColor: t.surface,
                    side: BorderSide(
                      color: audio.showSpanishTranslation ? t.primary : t.border,
                    ),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (audio.isTranslatingLyrics)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: SizedBox(
                              width: 11,
                              height: 11,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: t.primary,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.translate_rounded,
                            size: 13,
                            color: audio.showSpanishTranslation
                                ? t.primary
                                : t.textMuted,
                          ),
                        const SizedBox(width: 4),
                        Text(
                          'ES',
                          style: t.monoFont(TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: audio.showSpanishTranslation
                                ? t.primary
                                : t.textPrimary,
                          )),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (isSynced)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'SYNC',
                      style: t.monoFont(TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: t.textMuted.withValues(alpha: 0.8),
                        letterSpacing: 0.9,
                      )),
                    ),
                    const SizedBox(width: 6),
                    _offsetChip(
                      t: t,
                      label: '-0.5s',
                      onTap: () => audio.adjustLyricsOffset(-500),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: audio.lyricsOffsetMs != 0
                          ? audio.resetLyricsOffset
                          : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: audio.lyricsOffsetMs != 0
                              ? t.primary.withValues(alpha: 0.16)
                              : t.surface.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: audio.lyricsOffsetMs != 0
                                ? t.primary.withValues(alpha: 0.6)
                                : t.border.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          '${audio.lyricsOffsetMs >= 0 ? '+' : ''}${(audio.lyricsOffsetMs / 1000.0).toStringAsFixed(1)}s',
                          style: t.monoFont(TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: audio.lyricsOffsetMs != 0
                                ? t.primary
                                : t.textMuted,
                          )),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _offsetChip(
                      t: t,
                      label: '+0.5s',
                      onTap: () => audio.adjustLyricsOffset(500),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: audio.isLoadingLyrics
                  ? Center(child: CircularProgressIndicator(color: t.primary))
                  : audio.lyrics.isEmpty
                      ? Center(
                          child: Text(
                            'Sin letras disponibles para esta pista',
                            style: t.bodyFont(
                              TextStyle(color: t.textMuted, fontSize: 13),
                            ),
                          ),
                        )
                      : _constellationMode
                          ? ConstellationLyricsView(
                              tokens: t,
                              lines: audio.lyrics,
                              activeIdx: activeIdx,
                              isSynced: isSynced,
                              showTranslation: audio.showSpanishTranslation,
                              verseProgressNotifier: _verseProgressNotifier,
                              onJumpToLine: isSynced
                                  ? (idx) => _jumpToSyncedLine(audio, idx)
                                  : null,
                            )
                          : ShaderMask(
                              shaderCallback: (Rect bounds) =>
                                  const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.0, 0.08, 0.88, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                              ).createShader(bounds),
                              blendMode: BlendMode.dstIn,
                              child: NotificationListener<UserScrollNotification>(
                                onNotification: (n) {
                                  if (n.direction != ScrollDirection.idle) {
                                    _lastManualScroll = DateTime.now();
                                  }
                                  return false;
                                },
                                child: SingleChildScrollView(
                                  controller: _scrollCtrl,
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 18, 16, 56),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: List.generate(
                                        audio.lyrics.length, (i) {
                                      final line = audio.lyrics[i];
                                      final isActive =
                                          isSynced && i == activeIdx;

                                      return GestureDetector(
                                        key: _lineKeys[i],
                                        onTap: isSynced
                                            ? () => _jumpToSyncedLine(audio, i)
                                            : null,
                                        child: _buildThemedLyricLine(
                                          t: t,
                                          line: line,
                                          isActive: isActive,
                                          isSynced: isSynced,
                                          showTranslation:
                                              audio.showSpanishTranslation,
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                              ),
                            ),
            ),
          ],
        );
      },
    );
  }

  String _fmtTs(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '[$m:$s]';
  }

  Widget _buildThemedLyricLine({
    required AppThemeTokens t,
    required dynamic line,
    required bool isActive,
    required bool isSynced,
    required bool showTranslation,
  }) {
    final isTacticalLog = t.id == AppThemeId.batman ||
        t.id == AppThemeId.rainbowSix ||
        t.id == AppThemeId.nightwing ||
        t.id == AppThemeId.farCry5;
    final isComic = t.id == AppThemeId.spiderman || t.id == AppThemeId.rogue;
    final isGoku = t.id == AppThemeId.goku;
    final isAda = t.id == AppThemeId.adaWong;
    final isCenteredEditorial = t.id == AppThemeId.blackCat ||
        t.id == AppThemeId.floresMarchitas ||
        t.id == AppThemeId.wonderWoman ||
        t.id == AppThemeId.catwoman;

    final align = isAda
        ? TextAlign.right
        : (isCenteredEditorial ? TextAlign.center : TextAlign.left);
    final crossAlign = isAda
        ? CrossAxisAlignment.end
        : (isCenteredEditorial
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start);

    final textColor = isActive || !isSynced
        ? (isActive && (t.id == AppThemeId.wonderWoman || t.id == AppThemeId.goku)
            ? t.primary
            : t.textPrimary)
        : t.textMuted.withValues(alpha: 0.6);

    final baseStyle = isTacticalLog
        ? t.monoFont(TextStyle(
            fontSize: isActive ? 16.5 : 14,
            fontWeight: isActive || !isSynced ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
            height: 1.35,
          ))
        : t.headingFont(TextStyle(
            fontSize: isActive ? 20 : 16,
            fontWeight: isActive || !isSynced ? FontWeight.w700 : FontWeight.w500,
            fontStyle: (t.id == AppThemeId.blackCat || t.id == AppThemeId.floresMarchitas) &&
                    isActive
                ? FontStyle.italic
                : FontStyle.normal,
            color: textColor,
            height: 1.3,
          ));

    final content = Column(
      crossAxisAlignment: crossAlign,
      children: [
        if (isSynced && line.timestamp > Duration.zero)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              _fmtTs(line.timestamp as Duration),
              style: t.monoFont(TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: isActive ? t.primary : t.textMuted.withValues(alpha: 0.55),
              )),
            ),
          ),
        Text(
          line.text as String,
          textAlign: align,
          style: baseStyle,
        ),
        if (showTranslation &&
            line.translation != null &&
            (line.translation as String).isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            line.translation as String,
            textAlign: align,
            style: t.bodyFont(TextStyle(
              fontSize: isActive ? 13.5 : 12.5,
              color: isActive || !isSynced
                  ? t.secondary
                  : t.textMuted.withValues(alpha: 0.55),
              fontStyle: FontStyle.italic,
            )),
          ),
        ],
      ],
    );

    if (isComic && isActive) {
      final card = Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.black, width: 2),
          boxShadow: [
            BoxShadow(
              color: t.secondary,
              offset: const Offset(3.5, 3.5),
              blurRadius: 0,
            ),
          ],
        ),
        child: content,
      );
      return t.id == AppThemeId.spiderman
          ? Transform.rotate(angle: -0.015, child: card)
          : card;
    }

    if (isGoku && isActive) {
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(-0.12),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          decoration: BoxDecoration(
            color: t.primary.withValues(alpha: 0.14),
            border: Border(left: BorderSide(color: t.primary, width: 3.5)),
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(0.12),
            child: content,
          ),
        ),
      );
    }

    BoxDecoration deco;
    if (isTacticalLog) {
      deco = BoxDecoration(
        color: isActive ? t.primary.withValues(alpha: 0.11) : Colors.transparent,
        border: Border(
          left: BorderSide(
            color: isActive ? t.primary : Colors.transparent,
            width: 3,
          ),
        ),
      );
    } else if (isAda) {
      deco = BoxDecoration(
        color: isActive ? t.primary.withValues(alpha: 0.09) : Colors.transparent,
        border: Border(
          right: BorderSide(
            color: isActive ? t.primary : Colors.transparent,
            width: 3,
          ),
        ),
      );
    } else {
      deco = BoxDecoration(
        color: isActive ? t.primary.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(t.cardRadius),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 11),
      decoration: deco,
      child: content,
    );
  }

  Future<void> _showManualLyricsPicker(
    BuildContext context,
    AppThemeTokens t,
    AudioController audio,
  ) async {
    final track = audio.currentTrack;
    if (track == null) return;
    final queryCtrl = TextEditingController(
      text: '${LyricsService.sanitizeMetadata(track.title, track.artist).title} '
              '${LyricsService.sanitizeMetadata(track.title, track.artist).artist}'
          .trim(),
    );
    var loading = true;
    var candidates = <LyricsCandidate>[];

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        var initialized = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> runSearch([String? q]) async {
              setSheetState(() => loading = true);
              final res = await audio.searchManualLyricsCandidates(customQuery: q);
              if (ctx.mounted) {
                setSheetState(() {
                  candidates = res;
                  loading = false;
                });
              }
            }

            if (!initialized) {
              initialized = true;
              runSearch();
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              expand: false,
              builder: (_, scrollCtrl) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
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
                      const SizedBox(height: 12),
                      Text(
                        'Elegir letra (LRCLIB)',
                        style: t.headingFont(TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: t.textPrimary,
                        )),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: queryCtrl,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (v) => runSearch(v),
                              style: t.bodyFont(TextStyle(fontSize: 13, color: t.textPrimary)),
                              decoration: InputDecoration(
                                hintText: 'Buscar canción o artista...',
                                hintStyle: t.bodyFont(TextStyle(fontSize: 13, color: t.textMuted)),
                                isDense: true,
                                filled: true,
                                fillColor: t.surfaceLow,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: t.border),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: t.primary,
                              foregroundColor: t.bg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                            ),
                            onPressed: () => runSearch(queryCtrl.text),
                            child: const Text('Buscar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: loading
                            ? Center(child: CircularProgressIndicator(color: t.primary))
                            : candidates.isEmpty
                                ? Center(
                                    child: Text(
                                      'Sin resultados en LRCLIB. Prueba quitando palabras del título.',
                                      textAlign: TextAlign.center,
                                      style: t.bodyFont(
                                        TextStyle(color: t.textMuted, fontSize: 13),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    controller: scrollCtrl,
                                    itemCount: candidates.length,
                                    separatorBuilder: (_, __) =>
                                        Divider(height: 1, color: t.border),
                                    itemBuilder: (_, idx) {
                                      final c = candidates[idx];
                                      return ListTile(
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 2,
                                        ),
                                        onTap: () async {
                                          Navigator.pop(ctx);
                                          await audio.selectManualLyricsCandidate(c);
                                        },
                                        title: Text(
                                          c.trackName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.bodyFont(TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: t.textPrimary,
                                          )),
                                        ),
                                        subtitle: Text(
                                          '${c.artistName} • ${c.formattedDuration}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.monoFont(TextStyle(
                                            fontSize: 11,
                                            color: t.textMuted,
                                          )),
                                        ),
                                        trailing: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.hasSynced
                                                ? t.primary.withValues(alpha: 0.18)
                                                : t.surfaceLow,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: c.hasSynced ? t.primary : t.border,
                                            ),
                                          ),
                                          child: Text(
                                            c.hasSynced ? 'SYNC' : 'TEXTO',
                                            style: t.monoFont(TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: c.hasSynced ? t.primary : t.textMuted,
                                            )),
                                          ),
                                        ),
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
        );
      },
    );
    queryCtrl.dispose();
  }

  Widget _offsetChip({
    required AppThemeTokens t,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: t.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: t.border.withValues(alpha: 0.8)),
        ),
        child: Text(
          label,
          style: t.monoFont(TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: t.textPrimary,
          )),
        ),
      ),
    );
  }
}
