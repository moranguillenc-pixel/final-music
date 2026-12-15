import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/track_item.dart';
import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';
import 'clean_player_stage.dart';
import 'eq_sheet.dart';
import 'lyrics_view.dart';
import 'sound_waves_visualizer.dart';
import 'tactile_interactive.dart';
import 'theme_player_stages.dart';
import 'waveform_seek_bar.dart';

class NowPlayingPanel extends StatefulWidget {
  final AudioController audio;
  final bool enableHero;

  const NowPlayingPanel({
    super.key,
    required this.audio,
    this.enableHero = false,
  });

  @override
  State<NowPlayingPanel> createState() => _NowPlayingPanelState();
}

class _NowPlayingPanelState extends State<NowPlayingPanel> {
  static const Duration _wavesAutoHideDelay = Duration(seconds: 2);

  bool _showLyrics = false;
  bool _wavesControlsVisible = true;
  Timer? _autoHideTimer;
  bool _wasPlaying = false;
  PlayerStyle? _lastStyle;

  @override
  void initState() {
    super.initState();
    _wasPlaying = widget.audio.isPlaying;
    widget.audio.addListener(_onAudioChanged);
    widget.audio.settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    widget.audio.removeListener(_onAudioChanged);
    widget.audio.settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onAudioChanged() {
    final playing = widget.audio.isPlaying;
    if (playing == _wasPlaying) return;
    _wasPlaying = playing;
    if (widget.audio.settings.playerStyle == PlayerStyle.waves) {
      if (!playing) {
        _autoHideTimer?.cancel();
        if (!_wavesControlsVisible && mounted) {
          setState(() => _wavesControlsVisible = true);
        }
      } else {
        _scheduleWavesAutoHide();
      }
    }
  }

  void _onSettingsChanged() {
    final style = widget.audio.settings.playerStyle;
    if (style == _lastStyle) return;
    _lastStyle = style;
    _autoHideTimer?.cancel();
    if (style == PlayerStyle.waves) {
      if (mounted) setState(() => _wavesControlsVisible = true);
      if (widget.audio.isPlaying && !_showLyrics) {
        _scheduleWavesAutoHide();
      }
    } else if (!_wavesControlsVisible && mounted) {
      setState(() => _wavesControlsVisible = true);
    }
  }

  void _scheduleWavesAutoHide() {
    _autoHideTimer?.cancel();
    if (widget.audio.settings.playerStyle != PlayerStyle.waves) return;
    if (!widget.audio.isPlaying || _showLyrics) return;
    _autoHideTimer = Timer(_wavesAutoHideDelay, () {
      if (!mounted) return;
      if (widget.audio.settings.playerStyle == PlayerStyle.waves &&
          widget.audio.isPlaying &&
          !_showLyrics) {
        setState(() => _wavesControlsVisible = false);
      }
    });
  }

  void _onWavesUserInteraction() {
    if (widget.audio.settings.playerStyle != PlayerStyle.waves) return;
    if (!_wavesControlsVisible) {
      setState(() => _wavesControlsVisible = true);
    }
    _scheduleWavesAutoHide();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  IconData _styleIcon(PlayerStyle style) => switch (style) {
        PlayerStyle.thematic => Icons.auto_awesome_rounded,
        PlayerStyle.waves => Icons.waves_rounded,
      };

  Widget _buildAmbientBackdrop(
    AppThemeTokens t,
    String? thumbnailUrl,
    String? trackId, {
    double topAlpha = 0.78,
    double midAlpha = 0.86,
    double bottomAlpha = 0.96,
  }) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: t.bg),
          if (thumbnailUrl != null && thumbnailUrl.isNotEmpty)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              child: ImageFiltered(
                key: ValueKey(trackId ?? thumbnailUrl),
                imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Transform.scale(
                  scale: 1.12,
                  child: CachedNetworkImage(
                    imageUrl: thumbnailUrl,
                    memCacheWidth: 120,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                  ),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.52, 1.0],
                colors: [
                  t.bg.withValues(alpha: topAlpha),
                  t.bg.withValues(alpha: midAlpha),
                  t.bg.withValues(alpha: bottomAlpha),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tactileIconControl({
    required IconData icon,
    required Color color,
    required double size,
    required VoidCallback onTap,
    String? tooltip,
    bool active = false,
    required AppThemeTokens t,
    double boxSize = 48,
  }) {
    final child = TactileInteractive(
      onTap: onTap,
      pressedScale: t.motion.pressedScale,
      duration: t.motion.duration,
      curve: t.motion.curve,
      builder: (_, pressed, hovered) => AnimatedContainer(
        duration: t.motion.duration,
        curve: t.motion.curve,
        width: boxSize,
        height: boxSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? t.primary.withValues(alpha: 0.16)
              : (pressed || hovered)
                  ? t.surface.withValues(alpha: 0.55)
                  : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size, color: color),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip, child: child) : child;
  }

  Widget _buildCodecPill(AppThemeTokens t, String pillText) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: t.surface.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(t.cardRadius.clamp(4.0, 20.0)),
        border: Border.all(color: t.border.withValues(alpha: 0.75)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          pillText,
          maxLines: 1,
          style: t.monoFont(TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: t.secondary,
            letterSpacing: 0.6,
          )),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    AppThemeTokens t,
    AudioController audio,
    String pillText,
    PlayerStyle style,
  ) {
    return Row(
      children: [
        Flexible(child: _buildCodecPill(t, pillText)),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _tactileIconControl(
              t: t,
              boxSize: 42,
              icon: _styleIcon(style),
              size: 20,
              color: style == PlayerStyle.waves ? t.primary : t.textPrimary,
              active: style == PlayerStyle.waves,
              tooltip: style == PlayerStyle.waves
                  ? 'Modo Ondas (tocar para volver a Temático)'
                  : 'Modo Temático (tocar para activar Ondas)',
              onTap: () => audio.settings.cyclePlayerStyle(),
            ),
            _tactileIconControl(
              t: t,
              boxSize: 42,
              icon: Icons.graphic_eq_rounded,
              size: 21,
              color: audio.eqEnabled ? t.primary : t.textPrimary,
              active: audio.eqEnabled,
              tooltip: 'Ecualizador y Normalización',
              onTap: () => showEqualizerSheet(context, audio),
            ),
            _tactileIconControl(
              t: t,
              boxSize: 42,
              icon: Icons.lyrics_rounded,
              size: 21,
              color: _showLyrics ? t.primary : t.textPrimary,
              active: _showLyrics,
              tooltip: _showLyrics ? 'Ver carátula' : 'Ver letras y traducción',
              onTap: () {
                setState(() {
                  _showLyrics = !_showLyrics;
                  if (_showLyrics) {
                    _autoHideTimer?.cancel();
                    _wavesControlsVisible = true;
                  } else {
                    _scheduleWavesAutoHide();
                  }
                });
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSeekSection(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
  ) {
    return ValueListenableBuilder<Duration>(
      valueListenable: audio.positionNotifier,
      builder: (context, pos, _) {
        return Column(
          children: [
            WaveformSeekBar(
              trackId: track?.videoId ?? 'idle',
              position: pos,
              duration: audio.duration,
              activeColor: t.primary,
              inactiveColor: t.textMuted.withValues(alpha: 0.28),
              thumbColor: (t.id == AppThemeId.batman ||
                      t.id == AppThemeId.spiderman ||
                      t.id == AppThemeId.rogue ||
                      t.id == AppThemeId.goku ||
                      t.id == AppThemeId.wonderWoman)
                  ? t.secondary
                  : Colors.white,
              angularBars: t.shape == ThemeShape.chamfer ||
                  t.shape == ThemeShape.torn ||
                  t.shape == ThemeShape.filmstrip ||
                  t.shape == ThemeShape.comic,
              onSeek: (d) {
                audio.seek(d);
                _scheduleWavesAutoHide();
              },
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _fmt(pos),
                  style: t.monoFont(TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: t.textMuted,
                  )),
                ),
                Text(
                  _fmt(audio.duration),
                  style: t.monoFont(TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: t.textMuted,
                  )),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlaybackControls(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _tactileIconControl(
          t: t,
          icon: audio.isCurrentQueueLocked
              ? Icons.lock_rounded
              : Icons.shuffle_rounded,
          size: 22,
          color: audio.isCurrentQueueLocked ? t.primary : t.textMuted,
          active: audio.isCurrentQueueLocked,
          tooltip: audio.isCurrentQueueLocked
              ? 'Cola de "Yo" bloqueada (desbloquea en Cola)'
              : 'Mezclar cola',
          onTap: () {
            if (audio.isCurrentQueueLocked) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  duration: Duration(seconds: 2),
                  content: Text('🔒 Cola bloqueada — desbloquea en la pestaña Cola para mezclar'),
                ),
              );
              return;
            }
            audio.shuffleQueue();
            _scheduleWavesAutoHide();
          },
        ),
        _tactileIconControl(
          t: t,
          icon: Icons.skip_previous_rounded,
          size: 35,
          color: t.textPrimary,
          tooltip: 'Anterior',
          onTap: () {
            audio.previous();
            _scheduleWavesAutoHide();
          },
        ),
        ThemedPlayButton(
          tokens: t,
          isPlaying: audio.isPlaying,
          isBuffering: audio.isBuffering,
          onTap: () {
            if (track == null) {
              audio.playAt(0);
            } else {
              audio.togglePlayPause();
            }
          },
        ),
        _tactileIconControl(
          t: t,
          icon: Icons.skip_next_rounded,
          size: 35,
          color: t.textPrimary,
          tooltip: 'Siguiente',
          onTap: () {
            audio.next();
            _scheduleWavesAutoHide();
          },
        ),
        _tactileIconControl(
          t: t,
          icon: Icons.translate_rounded,
          size: 22,
          color: _showLyrics ? t.primary : t.textMuted,
          active: _showLyrics,
          tooltip: 'Letras y Traducción',
          onTap: () {
            setState(() {
              _showLyrics = !_showLyrics;
              if (_showLyrics) {
                _autoHideTimer?.cancel();
                _wavesControlsVisible = true;
              } else {
                _scheduleWavesAutoHide();
              }
            });
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final audio = widget.audio;

    return AnimatedBuilder(
      animation: audio.settings,
      builder: (context, _) {
        final style = audio.settings.playerStyle;
        final track = audio.currentTrack;
        final pillText = [
          audio.activeCodec,
          if (audio.normalizeLoudness) 'NORM',
          if (audio.eqEnabled) 'EQ',
        ].join(' • ');

        if (style == PlayerStyle.waves) {
          return _buildWavesLayout(t, audio, track, pillText, style);
        }
        return _buildThematicLayout(t, audio, track, pillText, style);
      },
    );
  }

  // ---------------------------------------------------------------------------
  // MODE 1: THEMATIC (12 genuinely distinct character layouts)
  // ---------------------------------------------------------------------------
  Widget _buildThematicLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildAmbientBackdrop(t, track?.thumbnailUrl, track?.videoId),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
            child: Column(
              children: [
                _buildTopBar(t, audio, pillText, style),
                const SizedBox(height: 10),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _showLyrics
                        ? LyricsView(key: const ValueKey('lyrics'), audio: audio)
                        : audio.settings.playerFrameMode == PlayerFrameMode.thematic
                            ? ThemePlayerStage(
                                key: ValueKey('stage_${t.id.name}_${track?.videoId}'),
                                tokens: t,
                                audio: audio,
                                track: track,
                                pillText: pillText,
                                enableHero: widget.enableHero,
                              )
                            : CleanPlayerStage(
                                key: ValueKey(
                                  'clean_${audio.settings.playerFrameMode.name}_${track?.videoId}',
                                ),
                                tokens: t,
                                audio: audio,
                                track: track,
                                frameMode: audio.settings.playerFrameMode,
                                enableHero: widget.enableHero,
                              ),
                  ),
                ),
                const SizedBox(height: 10),
                _buildSeekSection(t, audio, track),
                const SizedBox(height: 12),
                _buildPlaybackControls(t, audio, track),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // MODE 2: IMMERSIVE WAVES (Real Android FFT + 2s auto-hide UI)
  // ---------------------------------------------------------------------------
  Widget _buildWavesLayout(
    AppThemeTokens t,
    AudioController audio,
    TrackItem? track,
    String pillText,
    PlayerStyle style,
  ) {
    // Ensure timer is armed when entering Waves while already playing
    if (_wavesControlsVisible &&
        audio.isPlaying &&
        !_showLyrics &&
        (_autoHideTimer == null || !_autoHideTimer!.isActive)) {
      _scheduleWavesAutoHide();
    }

    final showUi = _wavesControlsVisible || _showLyrics || !audio.isPlaying;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _onWavesUserInteraction(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildAmbientBackdrop(
            t,
            track?.thumbnailUrl,
            track?.videoId,
            topAlpha: 0.86,
            midAlpha: 0.92,
            bottomAlpha: 0.98,
          ),
          // Fullscreen real-FFT sound waves
          Positioned.fill(
            child: SoundWavesVisualizer(
              isPlaying: audio.isPlaying,
              audioSessionId: audio.engine.androidAudioSessionId,
              primaryColor: t.primary,
              secondaryColor: t.secondary,
              highlightColor: t.textPrimary,
              backgroundColor: t.bg,
              trackSeed: track?.videoId ?? 'waves',
            ),
          ),
          // Auto-hiding overlay UI (fades completely out after 2s of inactivity while playing)
          SafeArea(
            top: false,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeInOut,
              opacity: showUi ? 1.0 : 0.0,
              child: IgnorePointer(
                ignoring: !showUi,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                  child: Column(
                    children: [
                      _buildTopBar(t, audio, pillText, style),
                      const SizedBox(height: 10),
                      Expanded(
                        child: _showLyrics
                            ? LyricsView(
                                key: const ValueKey('waves_lyrics'),
                                audio: audio,
                              )
                            : const SizedBox.expand(),
                      ),
                      if (!_showLyrics && track != null) ...[
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: t.headingFont(TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: t.textPrimary,
                          )),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track.displayArtist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: t.bodyFont(TextStyle(
                            fontSize: 13,
                            color: t.textMuted,
                          )),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _buildSeekSection(t, audio, track),
                      const SizedBox(height: 12),
                      _buildPlaybackControls(t, audio, track),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
