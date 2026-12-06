import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'services/audio_controller.dart';
import 'services/database_service.dart';
import 'services/lyrics_service.dart';
import 'services/media_session_handler.dart';
import 'services/settings_controller.dart';
import 'services/youtube_service.dart';
import 'theme/app_themes.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Platform.isAndroid) {
    MediaKit.ensureInitialized();
  }

  CarlitosAudioHandler? mediaHandler;
  if (Platform.isAndroid) {
    mediaHandler = await AudioService.init(
      builder: () => CarlitosAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.carlitos.music.channel.audio',
        androidNotificationChannelName: 'The Final Music',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
      ),
    );
  }

  final themeCtrl = ThemeController();
  await themeCtrl.load();

  final settings = SettingsController();
  await settings.load();

  final db = DatabaseService();
  final yt = YoutubeService();
  final lyrics = LyricsService(db);
  final audio = AudioController(
    db: db,
    yt: yt,
    lyricsService: lyrics,
    settings: settings,
    mediaHandler: mediaHandler,
  );
  await audio.init();

  runApp(CarlitosMusicApp(
    audio: audio,
    themeCtrl: themeCtrl,
    settings: settings,
  ));
}

class CarlitosMusicApp extends StatelessWidget {
  final AudioController audio;
  final ThemeController themeCtrl;
  final SettingsController settings;

  const CarlitosMusicApp({
    super.key,
    required this.audio,
    required this.themeCtrl,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([themeCtrl, settings]),
      builder: (context, _) {
        return MaterialApp(
          title: 'The Final Music',
          debugShowCheckedModeBanner: false,
          theme: buildMaterialTheme(themeCtrl.tokens),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: TextScaler.linear(settings.textScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: HomeScreen(
            audio: audio,
            themeCtrl: themeCtrl,
            settings: settings,
          ),
        );
      },
    );
  }
}
