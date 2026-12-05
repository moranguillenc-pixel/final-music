import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum NormalizationMode { faithful, dynamic }

class SettingsController extends ChangeNotifier {
  double textScale = 1.0; // 0.85 .. 1.35
  bool preloadNextTrack = true;
  bool autoTranslateLyrics = false;
  bool dataSaver = false;
  NormalizationMode normalizationMode = NormalizationMode.faithful;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    textScale = (prefs.getDouble('text_scale') ?? 1.0).clamp(0.85, 1.35);
    preloadNextTrack = prefs.getBool('preload_next_track') ?? true;
    autoTranslateLyrics = prefs.getBool('auto_translate_lyrics') ?? false;
    dataSaver = prefs.getBool('data_saver') ?? false;
    final modeIdx = prefs.getInt('normalization_mode') ?? 0;
    normalizationMode =
        NormalizationMode.values[modeIdx.clamp(0, NormalizationMode.values.length - 1)];
    notifyListeners();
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
}
