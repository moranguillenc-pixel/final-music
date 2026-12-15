import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum NormalizationMode { faithful, dynamic }

enum BackdropMode {
  dark,
  character,
  gallery,
  cover;

  String get label => switch (this) {
        BackdropMode.dark => 'Oscuro',
        BackdropMode.character => 'Personaje',
        BackdropMode.gallery => 'Mi Galería',
        BackdropMode.cover => 'Carátula',
      };
}

enum PlayerFrameMode {
  portrait4x5,
  square,
  vinyl,
  thematic;

  String get label => switch (this) {
        PlayerFrameMode.portrait4x5 => '4:5 Retrato',
        PlayerFrameMode.square => 'Cuadrada',
        PlayerFrameMode.vinyl => 'Vinilo',
        PlayerFrameMode.thematic => 'Temático',
      };
}

enum PlayerStyle {
  thematic,
  waves;

  String get label => switch (this) {
        PlayerStyle.thematic => 'Temático',
        PlayerStyle.waves => 'Ondas',
      };

  String get subtitle => switch (this) {
        PlayerStyle.thematic => 'Diseño único por personaje',
        PlayerStyle.waves => 'Ondas de sonido inmersivas',
      };
}

class SettingsController extends ChangeNotifier {
  double textScale = 1.0; // 0.85 .. 1.35
  bool preloadNextTrack = true;
  bool autoTranslateLyrics = false;
  bool dataSaver = false;
  NormalizationMode normalizationMode = NormalizationMode.faithful;
  PlayerStyle playerStyle = PlayerStyle.thematic;
  BackdropMode backdropMode = BackdropMode.character;
  PlayerFrameMode playerFrameMode = PlayerFrameMode.portrait4x5;
  double backdropOpacity = 0.48; // 0.0 .. 0.85
  double backdropBlur = 6.0; // 0.0 .. 24.0
  int bannerSlotIndex = 0; // 0 .. 2

  // User's custom Pinterest/gallery images stored locally in app documents.
  bool useCustomGalleryForArt = true;
  List<String> customGalleryPaths = [];

  String? customArtForTrack(String? videoId) {
    if (!useCustomGalleryForArt || customGalleryPaths.isEmpty) return null;
    final key = (videoId == null || videoId.isEmpty) ? 'default' : videoId;
    final idx = key.hashCode.abs() % customGalleryPaths.length;
    return customGalleryPaths[idx];
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    textScale = (prefs.getDouble('text_scale') ?? 1.0).clamp(0.85, 1.35);
    preloadNextTrack = prefs.getBool('preload_next_track') ?? true;
    autoTranslateLyrics = prefs.getBool('auto_translate_lyrics') ?? false;
    dataSaver = prefs.getBool('data_saver') ?? false;
    final modeIdx = prefs.getInt('normalization_mode') ?? 0;
    normalizationMode =
        NormalizationMode.values[modeIdx.clamp(0, NormalizationMode.values.length - 1)];
    final styleName = prefs.getString('player_style');
    if (styleName != null) {
      if (styleName == 'waves' || styleName == 'spectrum') {
        playerStyle = PlayerStyle.waves;
      } else {
        playerStyle = PlayerStyle.thematic;
      }
    }
    final bgModeIdx = prefs.getInt('backdrop_mode') ?? BackdropMode.character.index;
    backdropMode = BackdropMode.values[bgModeIdx.clamp(0, BackdropMode.values.length - 1)];
    final frameIdx = prefs.getInt('player_frame_mode') ?? PlayerFrameMode.portrait4x5.index;
    playerFrameMode = PlayerFrameMode.values[frameIdx.clamp(0, PlayerFrameMode.values.length - 1)];
    backdropOpacity = (prefs.getDouble('backdrop_opacity') ?? 0.48).clamp(0.0, 0.85);
    backdropBlur = (prefs.getDouble('backdrop_blur') ?? 6.0).clamp(0.0, 24.0);
    bannerSlotIndex = (prefs.getInt('banner_slot_index') ?? 0).clamp(0, 2);
    useCustomGalleryForArt = prefs.getBool('use_custom_gallery_art') ?? true;
    final savedPaths = prefs.getStringList('custom_gallery_paths') ?? [];
    customGalleryPaths = savedPaths.where((p) => File(p).existsSync()).toList();
    notifyListeners();
  }

  Future<int> pickAndAddCustomGalleryImages() async {
    final picker = ImagePicker();
    final picked = await picker.pickMultiImage(imageQuality: 90, maxWidth: 1400);
    if (picked.isEmpty) return 0;

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/custom_gallery');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }

    int added = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final xfile in picked) {
      final src = File(xfile.path);
      if (!src.existsSync()) continue;
      final ext = xfile.name.contains('.') ? xfile.name.split('.').last : 'jpg';
      final destPath = '${dir.path}/pin_${now}_$added.$ext';
      await src.copy(destPath);
      customGalleryPaths.add(destPath);
      added++;
    }

    if (added > 0) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('custom_gallery_paths', customGalleryPaths);
      notifyListeners();
    }
    return added;
  }

  Future<void> removeCustomGalleryImage(int index) async {
    if (index < 0 || index >= customGalleryPaths.length) return;
    final removed = customGalleryPaths.removeAt(index);
    try {
      final f = File(removed);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('custom_gallery_paths', customGalleryPaths);
    notifyListeners();
  }

  Future<void> clearCustomGallery() async {
    for (final p in customGalleryPaths) {
      try {
        final f = File(p);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    customGalleryPaths.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('custom_gallery_paths');
    notifyListeners();
  }

  Future<void> setUseCustomGalleryForArt(bool value) async {
    useCustomGalleryForArt = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_custom_gallery_art', value);
  }

  Future<void> setTextScale(double value) async {
    textScale = value.clamp(0.85, 1.35);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('text_scale', textScale);
  }

  Future<void> setPreloadNextTrack(bool value) async {
    preloadNextTrack = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('preload_next_track', value);
  }

  Future<void> setAutoTranslateLyrics(bool value) async {
    autoTranslateLyrics = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_translate_lyrics', value);
  }

  Future<void> setDataSaver(bool value) async {
    dataSaver = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('data_saver', value);
  }

  Future<void> setNormalizationMode(NormalizationMode mode) async {
    normalizationMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('normalization_mode', mode.index);
  }

  Future<void> setPlayerStyle(PlayerStyle style) async {
    if (playerStyle == style) return;
    playerStyle = style;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('player_style', style.name);
  }

  Future<void> cyclePlayerStyle() async {
    final nextIdx = (playerStyle.index + 1) % PlayerStyle.values.length;
    await setPlayerStyle(PlayerStyle.values[nextIdx]);
  }

  Future<void> setBackdropMode(BackdropMode mode) async {
    if (backdropMode == mode) return;
    backdropMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('backdrop_mode', mode.index);
  }

  Future<void> setPlayerFrameMode(PlayerFrameMode mode) async {
    if (playerFrameMode == mode) return;
    playerFrameMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('player_frame_mode', mode.index);
  }

  Future<void> setBackdropOpacity(double value) async {
    backdropOpacity = value.clamp(0.0, 0.85);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('backdrop_opacity', backdropOpacity);
  }

  Future<void> setBackdropBlur(double value) async {
    backdropBlur = value.clamp(0.0, 24.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('backdrop_blur', backdropBlur);
  }

  Future<void> setBannerSlotIndex(int index) async {
    final clamped = index.clamp(0, 2);
    if (bannerSlotIndex == clamped) return;
    bannerSlotIndex = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('banner_slot_index', clamped);
  }
}
