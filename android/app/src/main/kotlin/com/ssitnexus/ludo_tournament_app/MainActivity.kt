package com.ssitnexus.ludo_tournament_app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    /** A question from lib/services/sound_file_service.dart, while the file chooser is open. */
    private class SoundRequest(
        val result: MethodChannel.Result,
        val event: String,
        val maxBytes: Long
    )

    private var soundRequest: SoundRequest? = null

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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ludo/sounds")
            .setMethodCallHandler { call, result ->
                val event = call.argument<String>("event")
                val maxBytes = call.argument<Number>("maxBytes")
                if (call.method != "choose" || event == null || maxBytes == null) {
                    result.notImplemented()
                } else {
                    chooseSound(SoundRequest(result, event, maxBytes.toLong()))
                }
            }
    }

    private fun chooseSound(request: SoundRequest) {
        soundRequest?.result?.success(null)
        soundRequest = request
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("audio/*"),
                CHOOSE_SOUND
            )
        } catch (e: RuntimeException) { // no file chooser on this phone
            soundRequest = null
            request.result.error("unreadable", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != CHOOSE_SOUND) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val request = soundRequest ?: return
        soundRequest = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            request.result.success(null)
            return
        }
        Thread {
            var problem: String? = null
            var saved: Map<String, String>? = null
            try {
                saved = copySound(uri, request)
            } catch (e: TooBig) {
                problem = "too_big"
            } catch (e: NotSound) {
                problem = "not_sound"
            } catch (e: Exception) {
                problem = "unreadable"
            }
            runOnUiThread {
                if (problem == null) request.result.success(saved)
                else request.result.error(problem, null, null)
            }
        }.start()
    }

    private class TooBig : IOException()
    private class NotSound : IOException()

    /** Copies the file into private storage that Android doesn't back up online. */
    private fun copySound(uri: Uri, request: SoundRequest): Map<String, String> {
        val name = contentResolver
            .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "Sound"
        val folder = File(noBackupFilesDir, "sounds").apply { mkdirs() }
        // A new name each time, so the sound that was there before isn't played
        val copy = File(folder, "${request.event}_${System.currentTimeMillis()}")
        try {
            val input = contentResolver.openInputStream(uri) ?: throw IOException("No data")
            input.use { from ->
                copy.outputStream().use { to ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val read = from.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > request.maxBytes) throw TooBig()
                        to.write(buffer, 0, read)
                    }
                }
            }
            if (!isSound(copy)) throw NotSound()
        } catch (e: Exception) {
            copy.delete()
            throw e
        }
        return mapOf("path" to copy.path, "name" to name)
    }

    private fun isSound(file: File): Boolean {
        val reader = MediaMetadataRetriever()
        return try {
            reader.setDataSource(file.path)
            reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) != null
        } catch (e: RuntimeException) {
            false
        } finally {
            reader.release()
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

    private companion object {
        const val CHOOSE_SOUND = 7311
    }
}
