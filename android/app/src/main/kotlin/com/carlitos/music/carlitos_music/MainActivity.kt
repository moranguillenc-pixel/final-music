package com.carlitos.music.carlitos_music

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.audiofx.Visualizer
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.pow

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.carlitos.music/widget"
        private const val NETWORK_CHANNEL = "com.carlitos.music/network"
        private const val VIS_METHOD_CHANNEL = "com.carlitos.music/visualizer/methods"
        private const val VIS_EVENT_CHANNEL = "com.carlitos.music/visualizer/events"
        private const val REQ_RECORD_AUDIO = 9401
        private const val BAND_COUNT = 32
    }

    private var pendingPermResult: MethodChannel.Result? = null
    private var visualizer: Visualizer? = null
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, WIDGET_CHANNEL)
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

        MethodChannel(messenger, NETWORK_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "isUnmetered") {
                    result.success(isOnUnmeteredNetwork())
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(messenger, VIS_METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> {
                        result.success(hasRecordAudioPermission())
                    }
                    "requestPermission" -> {
                        if (hasRecordAudioPermission()) {
                            result.success(true)
                        } else if (pendingPermResult != null) {
                            result.success(false)
                        } else {
                            pendingPermResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                REQ_RECORD_AUDIO
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(messenger, VIS_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    val sessionId = (arguments as? Map<*, *>)?.get("sessionId") as? Int ?: 0
                    startVisualizer(sessionId)
                }

                override fun onCancel(arguments: Any?) {
                    stopVisualizer()
                    eventSink = null
                }
            }
        )
    }

    private fun hasRecordAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    private fun startVisualizer(sessionId: Int) {
        stopVisualizer()
        if (!hasRecordAudioPermission()) {
            mainHandler.post {
                eventSink?.error("PERMISSION_DENIED", "RECORD_AUDIO not granted", null)
            }
            return
        }
        try {
            val vis = Visualizer(sessionId)
            val range = Visualizer.getCaptureSizeRange()
            val targetSize = range[1].coerceAtMost(512).coerceAtLeast(range[0])
            vis.captureSize = targetSize
            val rate = (Visualizer.getMaxCaptureRate() / 2).coerceAtLeast(1000)

            vis.setDataCaptureListener(
                object : Visualizer.OnDataCaptureListener {
                    override fun onWaveFormDataCapture(
                        visualizer: Visualizer?,
                        waveform: ByteArray?,
                        samplingRate: Int
                    ) {
                        // Unused: we consume FFT directly.
                    }

                    override fun onFftDataCapture(
                        visualizer: Visualizer?,
                        fft: ByteArray?,
                        samplingRate: Int
                    ) {
                        if (fft == null || fft.size < 4) return
                        val bands = computeBands(fft)
                        mainHandler.post {
                            eventSink?.success(bands)
                        }
                    }
                },
                rate,
                false,
                true
            )
            vis.enabled = true
            visualizer = vis
        } catch (e: Exception) {
            stopVisualizer()
            mainHandler.post {
                eventSink?.error("VISUALIZER_INIT_FAILED", e.message ?: "init error", null)
            }
        }
    }

    private fun computeBands(fft: ByteArray): List<Double> {
        val bins = fft.size / 2
        val maxBin = (bins - 1).coerceAtLeast(1)
        val out = ArrayList<Double>(BAND_COUNT)

        for (i in 0 until BAND_COUNT) {
            val t0 = i.toDouble() / BAND_COUNT.toDouble()
            val t1 = (i + 1).toDouble() / BAND_COUNT.toDouble()
            // Logarithmic frequency mapping for musical balance
            val startBin = (1.0 * (maxBin.toDouble()).pow(t0)).toInt().coerceIn(1, maxBin)
            val endBin = (1.0 * (maxBin.toDouble()).pow(t1)).toInt().coerceIn(startBin, maxBin)

            var peak = 0.0
            for (b in startBin..endBin) {
                val re = fft[2 * b].toDouble()
                val im = if (2 * b + 1 < fft.size) fft[2 * b + 1].toDouble() else 0.0
                val mag = hypot(re, im)
                if (mag > peak) peak = mag
            }
            // Perceptual log scaling -> 0.0..1.0
            val dbNorm = if (peak <= 0.5) 0.0 else (ln(1.0 + peak * 1.4) / ln(180.0))
            // Slight treble lift so high frequencies stay visible
            val tilt = 0.85 + 0.35 * (i.toDouble() / BAND_COUNT.toDouble())
            out.add((dbNorm * tilt).coerceIn(0.0, 1.0))
        }
        return out
    }

    private fun stopVisualizer() {
        val vis = visualizer
        visualizer = null
        if (vis != null) {
            try {
                vis.enabled = false
            } catch (_: Exception) {}
            try {
                vis.release()
            } catch (_: Exception) {}
        }
    }

    private fun isOnUnmeteredNetwork(): Boolean {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return false
            val net = cm.activeNetwork ?: return false
            val caps = cm.getNetworkCapabilities(net) ?: return false
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) &&
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
        } catch (_: Exception) {
            false
        }
    }

    override fun onPause() {
        stopVisualizer()
        super.onPause()
    }

    override fun onDestroy() {
        stopVisualizer()
        eventSink = null
        super.onDestroy()
    }
}
