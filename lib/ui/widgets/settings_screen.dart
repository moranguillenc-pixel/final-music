import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/audio_controller.dart';
import '../../services/settings_controller.dart';
import '../../theme/app_themes.dart';
import 'eq_sheet.dart';
import 'wrapped_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AudioController audio;
  final ThemeController themeCtrl;
  final SettingsController settings;

  const SettingsScreen({
    super.key,
    required this.audio,
    required this.themeCtrl,
    required this.settings,
  });

  String _scaleLabel(double v) {
    if (v <= 0.90) return 'Pequeño';
    if (v <= 1.05) return 'Normal';
    if (v <= 1.20) return 'Grande';
    return 'Extra Grande';
  }

  String _settingsTitle(AppThemeId id) => switch (id) {
        AppThemeId.batman => 'BATCOMPUTER OS',
        AppThemeId.rainbowSix => 'TEAM RAINBOW // CONFIG',
        AppThemeId.nightwing => 'BLÜDHAVEN OS',
        AppThemeId.spiderman => 'DAILY BUGLE • AJUSTES',
        AppThemeId.blackCat => 'NOIR CONFIG // REEL',
        AppThemeId.rogue => 'DANGER ROOM • CONFIG',
        AppThemeId.floresMarchitas => 'Diario de Ajustes',
        AppThemeId.adaWong => 'DOSSIER CONFIG',
        AppThemeId.catwoman => 'GOTHAM VELVET',
        AppThemeId.wonderWoman => 'THEMYSCIRA • AJUSTES',
        AppThemeId.goku => 'SCOUTER // SISTEMA',
        AppThemeId.farCry5 => 'MANUAL DE RADIO FM',
        AppThemeId.marin => 'COSPLAY STUDIO OS',
        AppThemeId.zoey => 'HUNTR/X // CONSOLE',
        AppThemeId.nick => 'SAFE ROOM // CONFIG',
        AppThemeId.alya => 'CONSEJO ESTUDIANTIL',
        AppThemeId.patrickJane => 'CBI // CONFIGURACIÓN',
        AppThemeId.haimiya => 'ENFERMERÍA • AJUSTES',
        AppThemeId.shinHaein => 'LAST TRAIN // AUDIO',
        AppThemeId.akane => 'CAFÉ FAMILIA • AJUSTES',
        AppThemeId.waguri => 'Patisserie • Ajustes',
      };

  @override
  Widget build(BuildContext context) {
    final t = AppThemeTokens.of(context);
    final downloadedCount = audio.allTracks.where((tr) => tr.isDownloaded).length;

    return AnimatedBuilder(
      animation: Listenable.merge([audio, themeCtrl, settings]),
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            Text(
              _settingsTitle(t.id),
              style: t.headingFont(TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
                letterSpacing:
                    t.archetype == ThemeArchetype.tacticalHud ? 0.9 : 0.0,
              )),
            ),
            const SizedBox(height: 18),

            // Section: Estudio Visual (Personalización en vivo)
            _sectionHeader(t, 'ESTUDIO VISUAL'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: t.border.withValues(alpha: 0.8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fondo global de la app',
                    style: t.bodyFont(TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: BackdropMode.values.map((m) {
                      final active = settings.backdropMode == m;
                      return ChoiceChip(
                        label: Text(m.label),
                        selected: active,
                        selectedColor: t.primary.withValues(alpha: 0.28),
                        labelStyle: t.monoFont(TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? t.primary : t.textPrimary,
                        )),
                        side: BorderSide(
                          color: active ? t.primary : t.border,
                        ),
                        onSelected: (_) => settings.setBackdropMode(m),
                      );
                    }).toList(),
                  ),
                  if (settings.backdropMode == BackdropMode.character &&
                      t.galleryAssets.length > 1) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Foto favorita de ${t.name}',
                      style: t.bodyFont(TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: t.textMuted,
                      )),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(t.galleryAssets.length, (idx) {
                        final selected = settings.bannerSlotIndex == idx;
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: InkWell(
                            onTap: () => settings.setBannerSlotIndex(idx),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected ? t.primary : t.border,
                                  width: selected ? 2.4 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                t.galleryAssets[idx],
                                fit: BoxFit.cover,
                                alignment: const Alignment(0, -0.55),
                                cacheWidth: 160,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                  if (settings.backdropMode != BackdropMode.dark) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Opacidad fondo',
                            style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                          ),
                        ),
                        Text(
                          '${(settings.backdropOpacity * 100).round()}%',
                          style: t.monoFont(TextStyle(fontSize: 11, color: t.secondary)),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.backdropOpacity,
                      min: 0.0,
                      max: 0.85,
                      activeColor: t.primary,
                      onChanged: settings.setBackdropOpacity,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Blur fondo',
                            style: t.bodyFont(TextStyle(fontSize: 11.5, color: t.textMuted)),
                          ),
                        ),
                        Text(
                          '${settings.backdropBlur.round()} px',
                          style: t.monoFont(TextStyle(fontSize: 11, color: t.secondary)),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.backdropBlur,
                      min: 0.0,
                      max: 24.0,
                      activeColor: t.primary,
                      onChanged: settings.setBackdropBlur,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Encuadre del Reproductor',
                    style: t.bodyFont(TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: t.textPrimary,
                    )),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PlayerFrameMode.values.map((m) {
                      final active = settings.playerFrameMode == m;
                      return ChoiceChip(
                        label: Text(m.label),
                        selected: active,
                        selectedColor: t.primary.withValues(alpha: 0.28),
                        labelStyle: t.monoFont(TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? t.primary : t.textPrimary,
                        )),
                        side: BorderSide(
                          color: active ? t.primary : t.border,
                        ),
                        onSelected: (_) => settings.setPlayerFrameMode(m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Divider(color: t.border.withValues(alpha: 0.6), height: 1),
                  const SizedBox(height: 12),
                  Builder(builder: (context) {
                    final themePhotos = settings.customGalleryPathsFor(t.id);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Fotos extra de ${t.name} (${themePhotos.length})',
                                style: t.bodyFont(TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: t.textPrimary,
                                )),
                              ),
                            ),
                            if (themePhotos.isNotEmpty)
                              TextButton(
                                onPressed: () => settings.clearCustomGallery(t.id),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.redAccent,
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Vaciar',
                                    style: TextStyle(fontSize: 11.5)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Se guardan solo para el tema ${t.name} y se mezclan con sus portadas de Pinterest.',
                          style: t.bodyFont(
                              TextStyle(fontSize: 11, color: t.textMuted)),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              onPressed: () async {
                                final added = await settings
                                    .pickAndAddCustomGalleryImages(t.id);
                                if (added > 0 && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '$added foto(s) agregadas al tema ${t.name}',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: t.primary,
                                foregroundColor:
                                    t.primary.computeLuminance() > 0.45
                                        ? Colors.black
                                        : Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.add_photo_alternate_rounded,
                                  size: 18),
                              label: Text(
                                'Agregar a ${t.name}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        if (themePhotos.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 68,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: themePhotos.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (_, idx) {
                                final path = themePhotos[idx];
                                return Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.file(
                                        File(path),
                                        width: 54,
                                        height: 68,
                                        fit: BoxFit.cover,
                                        alignment: const Alignment(0, -0.35),
                                        cacheWidth: 140,
                                      ),
                                    ),
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: InkWell(
                                        onTap: () => settings
                                            .removeCustomGalleryImage(
                                                t.id, idx),
                                        child: Container(
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.72),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.close_rounded,
                                              size: 12, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeThumbColor: t.primary,
                          title: Text(
                            'Usar portadas del tema en Reproductor',
                            style: t.bodyFont(
                                TextStyle(fontSize: 12, color: t.textPrimary)),
                          ),
                          subtitle: Text(
                            'Combina las de Pinterest + tus fotos extra de ${t.name}',
                            style: t.bodyFont(
                                TextStyle(fontSize: 10.5, color: t.textMuted)),
                          ),
                          value: settings.useCustomGalleryForArt,
                          onChanged: settings.setUseCustomGalleryForArt,
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Section: Apariencia y Temas (carrusel horizontal de portadas reales)
            _sectionHeader(t, 'TEMAS (${AppThemeId.values.length})'),
            const SizedBox(height: 10),
            SizedBox(
              height: 134,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: AppThemeId.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, idx) {
                  final id = AppThemeId.values[idx];
                  final theme = appThemes[id]!;
                  final selected = themeCtrl.current == id;
                  final previewAsset = theme.galleryAssets.isNotEmpty
                      ? theme.galleryAssets.first
                      : theme.bannerAsset;
                  return InkWell(
                    onTap: () => themeCtrl.setTheme(id),
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? theme.primary
                              : t.border.withValues(alpha: 0.7),
                          width: selected ? 2.4 : 1.0,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: theme.primary.withValues(alpha: 0.35),
                                  blurRadius: 12,
                                ),
                              ]
                            : null,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (previewAsset != null)
                            Image.asset(
                              previewAsset,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -0.58),
                              cacheWidth: 220,
                            )
                          else
                            ColoredBox(color: theme.surface),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.42, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.88),
                                ],
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: theme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          Positioned(
                            left: 7,
                            right: 6,
                            bottom: 7,
                            child: Text(
                              theme.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodyFont(const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                height: 1.08,
                                color: Colors.white,
                              )),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => openWrappedScreen(context, audio.db),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      t.primary.withValues(alpha: 0.22),
                      t.surface.withValues(alpha: 0.88),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.primary.withValues(alpha: 0.42)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: t.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tu Wrapped',
                            style: t.bodyFont(TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary,
                            )),
                          ),
                          Text(
                            'Horas, artistas y canciones top',
                            style: t.bodyFont(TextStyle(
                              fontSize: 11,
                              color: t.textMuted,
                            )),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, size: 14, color: t.primary),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 22),

            // Section: Estilo del Reproductor
            _sectionHeader(t, 'ESTILO DEL REPRODUCTOR'),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.15,
              children: PlayerStyle.values.map((style) {
                final selected = settings.playerStyle == style;
                final icon = switch (style) {
                  PlayerStyle.thematic => Icons.auto_awesome_rounded,
                  PlayerStyle.waves => Icons.waves_rounded,
                };
                return InkWell(
                  borderRadius: BorderRadius.circular(t.cardRadius),
                  onTap: () => settings.setPlayerStyle(style),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected ? t.surfaceHigh : t.surface,
                      borderRadius: BorderRadius.circular(t.cardRadius),
                      border: Border.all(
                        color: selected ? t.primary : t.border,
                        width: selected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(
                              icon,
                              size: 18,
                              color: selected ? t.primary : t.textMuted,
                            ),
                            if (selected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: t.primary,
                              ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              style.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.headingFont(TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
                              )),
                            ),
                            Text(
                              style.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.bodyFont(TextStyle(
                                fontSize: 10.5,
                                color: t.textMuted,
                              )),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 22),

            // Section: Tamaño de letra
            _sectionHeader(t, 'TEXTO Y LEGIBILIDAD'),
            const SizedBox(height: 8),
            _card(
              t,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tamaño de letra',
                        style: t.bodyFont(TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        )),
                      ),
                      Text(
                        '${_scaleLabel(settings.textScale)} (${(settings.textScale * 100).round()}%)',
                        style: t.monoFont(TextStyle(fontSize: 12, color: t.primary)),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.textScale,
                    min: 0.85,
                    max: 1.35,
                    divisions: 10,
                    activeColor: t.primary,
                    inactiveColor: t.surfaceHigh,
                    onChanged: settings.setTextScale,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Aa', style: TextStyle(fontSize: 12, color: t.textMuted)),
                      Text('Aa', style: TextStyle(fontSize: 18, color: t.textPrimary)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Section: Reproducción y Audio
            _sectionHeader(t, 'AUDIO Y REPRODUCCIÓN'),
            const SizedBox(height: 8),
            _card(
              t,
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Precarga instantánea de siguiente canción',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      'Descarga el siguiente tema en caché para cambiar sin pausa',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    value: settings.preloadNextTrack,
                    activeThumbColor: t.primary,
                    onChanged: settings.setPreloadNextTrack,
                  ),
                  Divider(color: t.border, height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Normalización de volumen',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      'Protege contra saturación y nivela el volumen entre canciones',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    value: audio.normalizeLoudness,
                    activeThumbColor: t.secondary,
                    onChanged: audio.toggleNormalization,
                  ),
                  if (audio.normalizeLoudness) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Fiel (Opción A)')),
                            selected: settings.normalizationMode == NormalizationMode.faithful,
                            selectedColor: t.primary.withValues(alpha: 0.22),
                            labelStyle: t.bodyFont(TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: settings.normalizationMode == NormalizationMode.faithful
                                  ? t.primary
                                  : t.textMuted,
                            )),
                            onSelected: (_) async {
                              await settings.setNormalizationMode(NormalizationMode.faithful);
                              await audio.refreshAudioFilters();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Dinámico (Opción B)')),
                            selected: settings.normalizationMode == NormalizationMode.dynamic,
                            selectedColor: t.primary.withValues(alpha: 0.22),
                            labelStyle: t.bodyFont(TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: settings.normalizationMode == NormalizationMode.dynamic
                                  ? t.primary
                                  : t.textMuted,
                            )),
                            onSelected: (_) async {
                              await settings.setNormalizationMode(NormalizationMode.dynamic);
                              await audio.refreshAudioFilters();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Divider(color: t.border, height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.graphic_eq_rounded, color: t.primary),
                    title: Text(
                      'Ecualizador de 10 bandas',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      audio.eqEnabled ? 'Activo • Preset: ${audio.activePreset}' : 'Desactivado',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: t.textMuted),
                    onTap: () => showEqualizerSheet(context, audio),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Section: Letras y Datos
            _sectionHeader(t, 'LETRAS Y ALMACENAMIENTO'),
            const SizedBox(height: 8),
            _card(
              t,
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Traducir letras al español automáticamente',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      'Muestra la traducción debajo de cada verso en inglés/japonés',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    value: settings.autoTranslateLyrics,
                    activeThumbColor: t.primary,
                    onChanged: settings.setAutoTranslateLyrics,
                  ),
                  Divider(color: t.border, height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Modo ahorro de datos móviles',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      'Desactiva la precarga en segundo plano cuando uses 4G/5G',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    value: settings.dataSaver,
                    activeThumbColor: t.secondary,
                    onChanged: settings.setDataSaver,
                  ),
                  Divider(color: t.border, height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.offline_pin_rounded, color: t.secondary),
                    title: Text(
                      'Modo Viaje / Caché',
                      style: t.bodyFont(TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.textPrimary)),
                    ),
                    subtitle: Text(
                      '$downloadedCount canciones guardadas offline • ${audio.allTracks.length} en biblioteca',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        await audio.yt.clearPreloadCache();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Caché temporal limpiada')),
                          );
                        }
                      },
                      child: Text('Limpiar caché', style: TextStyle(color: t.primary)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Section: Respaldo local de base de datos (.db)
            _sectionHeader(t, 'RESPALDO DE HISTORIAL Y BIBLIOTECA'),
            const SizedBox(height: 8),
            _card(
              t,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.upload_file_rounded, color: t.primary),
                    title: Text(
                      'Exportar copia de seguridad (.db)',
                      style: t.bodyFont(TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      )),
                    ),
                    subtitle: Text(
                      'Guarda historial, playlists y letras en Download/',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        try {
                          final savedPath = await audio.db.exportDatabaseBackup();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Copia guardada en: $savedPath')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error al exportar: $e')),
                            );
                          }
                        }
                      },
                      child: Text('Exportar', style: TextStyle(color: t.primary)),
                    ),
                  ),
                  Divider(color: t.border, height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.download_for_offline_rounded, color: t.secondary),
                    title: Text(
                      'Importar copia (.db)',
                      style: t.bodyFont(TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      )),
                    ),
                    subtitle: Text(
                      'Restaura the_final_music_backup.db desde Download/',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: t.surface,
                            title: Text(
                              'Importar copia de seguridad',
                              style: TextStyle(color: t.textPrimary),
                            ),
                            content: Text(
                              'Se reemplazará la base de datos local actual con the_final_music_backup.db de Download/. ¿Continuar?',
                              style: TextStyle(color: t.textMuted),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: Text('Cancelar', style: TextStyle(color: t.textMuted)),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: t.primary,
                                  foregroundColor: t.bg,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Restaurar'),
                              ),
                            ],
                          ),
                        );
                        if (confirm != true) return;
                        try {
                          final importedPath = await audio.db.importDatabaseBackup();
                          await audio.reloadLibraryAfterRestore();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Copia restaurada desde: $importedPath')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error al importar: $e')),
                            );
                          }
                        }
                      },
                      child: Text('Importar', style: TextStyle(color: t.secondary)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Section: Cuenta YouTube Music (OAuth)
            _sectionHeader(t, 'CUENTA YOUTUBE MUSIC (OAuth)'),
            const SizedBox(height: 8),
            _card(
              t,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      audio.ytAuth.isSignedIn
                          ? Icons.verified_user_rounded
                          : Icons.account_circle_outlined,
                      color: audio.ytAuth.isSignedIn ? t.secondary : t.textMuted,
                    ),
                    title: Text(
                      audio.ytAuth.isSignedIn
                          ? 'Cuenta Google conectada'
                          : 'Sin sesión en YouTube Music',
                      style: t.bodyFont(TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.textPrimary,
                      )),
                    ),
                    subtitle: Text(
                      audio.ytAuth.isSignedIn
                          ? (audio.ytAuth.userEmail ??
                              'Listo para agregar canciones a tu playlist')
                          : audio.ytAuth.needsDesktopClientConfig
                              ? 'Falta configurar Client ID / Secret de escritorio'
                              : 'Permite agregar canciones directo desde el buscador',
                      style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                    ),
                    trailing: audio.ytAuth.isSignedIn
                        ? TextButton(
                            onPressed: () async {
                              await audio.ytAuth.signOut();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Sesión de Google cerrada')),
                                );
                              }
                            },
                            child: Text('Desconectar', style: TextStyle(color: t.textMuted)),
                          )
                        : FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: t.primary,
                              foregroundColor: t.bg,
                            ),
                            onPressed: () async {
                              if (audio.ytAuth.needsDesktopClientConfig) {
                                await _showDesktopOAuthDialog(context, audio, t);
                                return;
                              }
                              try {
                                final ok = await audio.ytAuth.signIn();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Conectado con Google correctamente'
                                            : 'Inicio de sesión cancelado',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error OAuth: $e')),
                                  );
                                }
                              }
                            },
                            child: const Text('Conectar'),
                          ),
                  ),
                  if (Theme.of(context).platform == TargetPlatform.linux ||
                      audio.ytAuth.needsDesktopClientConfig) ...[
                    Divider(color: t.border, height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.vpn_key_rounded, color: t.primary),
                      title: Text(
                        'Credenciales OAuth Desktop (Linux)',
                        style: t.bodyFont(TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: t.textPrimary,
                        )),
                      ),
                      subtitle: Text(
                        audio.ytAuth.needsDesktopClientConfig
                            ? 'No configuradas (se guardan en archivo local chmod 600)'
                            : 'Configuradas localmente (${audio.ytAuth.desktopClientId.length > 14 ? '${audio.ytAuth.desktopClientId.substring(0, 14)}...' : audio.ytAuth.desktopClientId})',
                        style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
                      ),
                      trailing: TextButton(
                        onPressed: () => _showDesktopOAuthDialog(context, audio, t),
                        child: Text('Configurar', style: TextStyle(color: t.primary)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showDesktopOAuthDialog(
    BuildContext context,
    AudioController audio,
    AppThemeTokens t,
  ) async {
    final idCtrl = TextEditingController(text: audio.ytAuth.desktopClientId);
    final secretCtrl = TextEditingController(text: audio.ytAuth.desktopClientSecret);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          'OAuth Desktop (CachyOS)',
          style: t.headingFont(TextStyle(color: t.textPrimary, fontSize: 18)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Se guardarán solo en tu máquina (~/.local/share/.../yt_oauth.json con permisos 600), nunca en el código.',
              style: t.bodyFont(TextStyle(fontSize: 12, color: t.textMuted)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: idCtrl,
              style: t.bodyFont(TextStyle(fontSize: 13, color: t.textPrimary)),
              decoration: InputDecoration(
                labelText: 'Desktop Client ID',
                labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: secretCtrl,
              obscureText: true,
              style: t.bodyFont(TextStyle(fontSize: 13, color: t.textPrimary)),
              decoration: InputDecoration(
                labelText: 'Desktop Client Secret',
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
              final cid = idCtrl.text.trim();
              final csec = secretCtrl.text.trim();
              if (cid.isEmpty || csec.isEmpty) return;
              await audio.ytAuth.configureDesktopClient(
                clientId: cid,
                clientSecret: csec,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Credenciales OAuth Desktop guardadas (chmod 600)'),
                  ),
                );
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    idCtrl.dispose();
    secretCtrl.dispose();
  }

  Widget _sectionHeader(AppThemeTokens t, String label) {
    return Row(
      children: [
        if (t.id == AppThemeId.rainbowSix || t.id == AppThemeId.batman)
          Container(
            width: 3,
            height: 12,
            margin: const EdgeInsets.only(right: 6),
            color: t.primary,
          ),
        Text(
          label,
          style: t.monoFont(TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: t.id == AppThemeId.wonderWoman || t.id == AppThemeId.goku
                ? t.primary
                : t.textMuted,
            letterSpacing: 1.2,
          )),
        ),
      ],
    );
  }

  Widget _card(AppThemeTokens t, {required Widget child}) {
    final isComic = t.id == AppThemeId.spiderman || t.id == AppThemeId.rogue;
    final isR6OrGoku = t.id == AppThemeId.rainbowSix || t.id == AppThemeId.goku;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.cardRadius),
        border: isR6OrGoku
            ? Border(
                left: BorderSide(color: t.primary, width: 3),
                top: BorderSide(color: t.border),
                right: BorderSide(color: t.border),
                bottom: BorderSide(color: t.border),
              )
            : Border.all(
                color: isComic ? Colors.black : t.border,
                width: isComic ? 1.8 : 1.0,
              ),
        boxShadow: isComic
            ? [
                BoxShadow(
                  color: t.id == AppThemeId.spiderman ? t.secondary : t.primary,
                  offset: const Offset(3, 3),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}
