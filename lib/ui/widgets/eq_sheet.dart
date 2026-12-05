import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../theme/app_themes.dart';

Future<void> showEqualizerSheet(BuildContext context, AudioController audio) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EqSheet(audio: audio),
  );
}

class _EqSheet extends StatelessWidget {
  final AudioController audio;
  static const _labels = ['31', '62', '125', '250', '500', '1K', '2K', '4K', '8K', '16K'];

  const _EqSheet({required this.audio});

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);

    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius * 1.4)),
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Motor de Audio & Ecualizador',
                    style: t.headingFont(TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  Switch(
                    value: audio.eqEnabled,
                    activeColor: t.primary,
                    onChanged: audio.toggleEq,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: t.surfaceLow,
                  borderRadius: BorderRadius.circular(t.cardRadius),
                  border: Border.all(color: t.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Normalización inteligente (Loudness)',
                            style: t.bodyFont(TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: t.textPrimary,
                            )),
                          ),
                          Text(
                            'Equilibra el volumen de covers y pistas bajas sin saturar',
                            style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: audio.normalizeLoudness,
                      activeColor: t.secondary,
                      onChanged: audio.toggleNormalization,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in defaultEqPresets)
                    ChoiceChip(
                      label: Text(preset.name),
                      selected: audio.activePreset == preset.name,
                      selectedColor: t.primary,
                      backgroundColor: t.surfaceLow,
                      labelStyle: t.bodyFont(TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: audio.activePreset == preset.name ? t.bg : t.textPrimary,
                      )),
                      onSelected: (_) => audio.setEqPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 170,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(10, (i) {
                    return Column(
                      children: [
                        Text(
                          '${audio.eqGains[i].round()}',
                          style: t.monoFont(TextStyle(fontSize: 10, color: t.textMuted)),
                        ),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Slider(
                              value: audio.eqGains[i],
                              min: -12,
                              max: 12,
                              activeColor: audio.eqEnabled ? t.primary : t.textMuted,
                              inactiveColor: t.surfaceHigh,
                              onChanged: (v) => audio.setEqBand(i, v),
                            ),
                          ),
                        ),
                        Text(
                          _labels[i],
                          style: t.monoFont(TextStyle(fontSize: 10, color: t.textMuted)),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
