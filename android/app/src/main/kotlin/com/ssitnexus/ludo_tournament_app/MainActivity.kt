package com.ssitnexus.ludo_tournament_app

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val vibrator: Vibrator? by lazy {
        val found = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        found?.takeIf { it.hasVibrator() }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called by lib/services/haptics.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ludo/haptics")
            .setMethodCallHandler { call, result ->
                val timings = call.argument<List<Int>>("timings")
                val strengths = call.argument<List<Int>>("strengths")
                if (call.method != "play" || timings == null || strengths == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    vibrate(
                        LongArray(timings.size) { timings[it].toLong() },
                        strengths.toIntArray()
                    )
                    result.success(null)
                } catch (e: RuntimeException) {
                    result.error("vibrate", e.message, null)
                }
            }
    }

    /** Marked as part of a game, so the phone's touch feedback setting doesn't silence it. */
    private fun vibrate(timings: LongArray, strengths: IntArray) {
        val vibrator = vibrator ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
            return
        }
        // Phones that can't vary the strength use full strength for anything above 0
        val effect = VibrationEffect.createWaveform(timings, strengths, -1)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(
                effect,
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_MEDIA)
            )
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).build()
            )
        }
    }
}
