package com.carlitos.music.carlitos_music

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.carlitos.music/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "updateWidget") {
                    val title = call.argument<String>("title") ?: "The Final Music"
                    val artist = call.argument<String>("artist") ?: ""
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    MusicAppWidgetProvider.saveAndRefresh(this, title, artist, isPlaying)
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }
}
