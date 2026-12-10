import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';

class LyricsView extends StatefulWidget {
  final AudioController audio;

  const LyricsView({super.key, required this.audio});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollCtrl = ScrollController();
  List<GlobalKey> _lineKeys = const [];
  int _lastActive = -1;
  String? _lastTrackId;
  bool _lastShowTranslation = false;
  DateTime _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
  double? _lastPlainScrollTarget;
  bool _plainStateChanged = false;
  bool _plainPostFrameScheduled = false;
  double _pendingPlainProgress = 0.0;

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _syncLineKeys(String? trackId, int count, bool showTranslation) {
    if (trackId != _lastTrackId || _lineKeys.length != count) {
      _lastTrackId = trackId;
      _lastActive = -1;
      _lastManualScroll = DateTime.fromMillisecondsSinceEpoch(0);
      _lastPlainScrollTarget = null;
      _plainStateChanged = true;
      _lineKeys = List.generate(count, (_) => GlobalKey());
    }
    if (_lastShowTranslation != showTranslation) {
      _lastShowTranslation = showTranslation;
      _lastActive = -1;
      _lastPlainScrollTarget = null;
      _plainStateChanged = true;
    }
  }

  void _schedulePlainAutoScroll(double progress) {
    _pendingPlainProgress = progress;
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
      final diffFromCurrent = (targetOffset - _scrollCtrl.offset).abs();
      final diffFromLastTarget = _lastPlainScrollTarget == null
          ? double.infinity
          : (targetOffset - _lastPlainScrollTarget!).abs();
      final stateChanged = _plainStateChanged;
      _plainStateChanged = false;

      if ((diffFromCurrent >= 6.0 && diffFromLastTarget >= 6.0) ||
          (stateChanged && diffFromCurrent >= 1.0)) {
        _lastPlainScrollTarget = targetOffset;
        _scrollCtrl.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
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

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;
    final currentId = audio.currentTrack?.videoId;
    _syncLineKeys(currentId, audio.lyrics.length, audio.showSpanishTranslation);

    return ValueListenableBuilder<Duration>(
      valueListenable: audio.positionNotifier,
      builder: (context, pos, _) {
        final activeIdx = _findActiveIndex(pos);
        final isSynced = activeIdx >= 0;
        final recentlyScrolled = DateTime.now().difference(_lastManualScroll) <
            const Duration(seconds: 4);

        if (isSynced) {
          _lastPlainScrollTarget = null;
          _plainStateChanged = false;
          if (!recentlyScrolled && activeIdx != _lastActive) {
            _lastActive = activeIdx;
            _scrollToLine(activeIdx);
          }
        } else if (audio.lyrics.isNotEmpty && !audio.isLoadingLyrics) {
          if (recentlyScrolled) {
            _lastPlainScrollTarget = null;
            _plainStateChanged = true;
          } else {
            final totalDuration = audio.duration > Duration.zero
                ? audio.duration
                : Duration(seconds: audio.currentTrack?.durationSeconds ?? 0);
            if (totalDuration > Duration.zero) {
              final rawFraction =
                  (pos.inMilliseconds / totalDuration.inMilliseconds)
                      .clamp(0.0, 1.0);
              // Keep a small 5% top/bottom ease so intro/outro don't overshoot
              final progress = ((rawFraction - 0.05) / 0.90).clamp(0.0, 1.0);
              _schedulePlainAutoScroll(progress);
            }
          }
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    isSynced ? 'LETRAS SINCRONIZADAS' : 'LETRAS',
                    style: t.monoFont(TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: t.textMuted,
                      letterSpacing: 1.1,
                    )),
                  ),
                  FilterChip(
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
                            padding: const EdgeInsets.only(right: 6),
                            child: SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: t.primary,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.translate_rounded,
                            size: 14,
                            color: audio.showSpanishTranslation
                                ? t.primary
                                : t.textMuted,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          'Traducir al Español',
                          style: t.bodyFont(TextStyle(
                            fontSize: 11.5,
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
                      : NotificationListener<UserScrollNotification>(
                          onNotification: (n) {
                            if (n.direction != ScrollDirection.idle) {
                              _lastManualScroll = DateTime.now();
                              _lastPlainScrollTarget = null;
                              _plainStateChanged = true;
                            }
                            return false;
                          },
                          child: SingleChildScrollView(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 20,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: List.generate(audio.lyrics.length, (i) {
                                final line = audio.lyrics[i];
                                final isActive = isSynced && i == activeIdx;

                                return GestureDetector(
                                  key: _lineKeys[i],
                                  onTap: isSynced
                                      ? () {
                                          _lastManualScroll =
                                              DateTime.fromMillisecondsSinceEpoch(0);
                                          _lastActive = i;
                                          audio.seek(line.timestamp);
                                          _scrollToLine(i);
                                        }
                                      : null,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? t.primary.withValues(alpha: 0.1)
                                          : Colors.transparent,
                                      borderRadius:
                                          BorderRadius.circular(t.cardRadius),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          line.text,
                                          style: t.headingFont(TextStyle(
                                            fontSize: isActive ? 19 : 16,
                                            fontWeight: isActive || !isSynced
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: isActive || !isSynced
                                                ? t.textPrimary
                                                : t.textMuted
                                                    .withValues(alpha: 0.65),
                                          )),
                                        ),
                                        if (audio.showSpanishTranslation &&
                                            line.translation != null &&
                                            line.translation!.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            line.translation!,
                                            style: t.bodyFont(TextStyle(
                                              fontSize: isActive ? 13.5 : 12.5,
                                              color: isActive || !isSynced
                                                  ? t.secondary
                                                  : t.textMuted
                                                      .withValues(alpha: 0.55),
                                              fontStyle: FontStyle.italic,
                                            )),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }
}
