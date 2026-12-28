package com.xin.flaremusic

import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import androidx.core.content.ContextCompat
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter presentation host. Playback remains owned by FlarePlaybackService/Media3;
 * this bridge only forwards commands and reports the active media-session state.
 */
class PremiumPlayerActivity : FlutterActivity() {
    private var controller: MediaController? = null
    private var controllerFuture: com.google.common.util.concurrent.ListenableFuture<MediaController>? = null
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            val active = controller
            when (call.method) {
                "getState" -> result.success(active?.let(::playerState) ?: emptyState())
                "play" -> { active?.play(); result.success(active != null) }
                "pause" -> { active?.pause(); result.success(active != null) }
                "next" -> { active?.seekToNextMediaItem(); result.success(active != null) }
                "previous" -> { active?.seekToPreviousMediaItem(); result.success(active != null) }
                "seekTo" -> {
                    val position = call.argument<Number>("positionMs")?.toLong()
                    if (active != null && position != null) active.seekTo(position)
                    result.success(active != null && position != null)
                }
                "openLegacy" -> {
                    startActivity(Intent(this, MainActivity::class.java))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onStart() {
        super.onStart()
        val token = SessionToken(this, ComponentName(this, FlarePlaybackService::class.java))
        controllerFuture = MediaController.Builder(this, token).buildAsync()
        controllerFuture?.addListener({
            try {
                controller = controllerFuture?.get()
                controller?.addListener(listener)
                publishState()
            } catch (_: Exception) {
                publishState()
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private val listener = object : androidx.media3.common.Player.Listener {
        override fun onEvents(player: androidx.media3.common.Player, events: androidx.media3.common.Player.Events) {
            publishState()
        }
    }

    private fun publishState() {
        runOnUiThread { channel?.invokeMethod("playerState", controller?.let(::playerState) ?: emptyState()) }
    }

    private fun playerState(player: MediaController): Map<String, Any?> {
        val metadata = player.mediaMetadata
        return mapOf(
            "title" to (metadata.title?.toString() ?: ""),
            "artist" to (metadata.artist?.toString() ?: ""),
            "album" to (metadata.albumTitle?.toString() ?: ""),
            "playing" to player.isPlaying,
            "positionMs" to player.currentPosition,
            "durationMs" to player.duration.takeIf { it >= 0 } ,
            "hasMedia" to (player.mediaItemCount > 0)
        )
    }

    private fun emptyState() = mapOf(
        "title" to "", "artist" to "", "album" to "",
        "playing" to false, "positionMs" to 0L,
        "durationMs" to null, "hasMedia" to false
    )

    override fun onStop() {
        controller?.removeListener(listener)
        controllerFuture?.let { MediaController.releaseFuture(it) }
        controller = null
        controllerFuture = null
        super.onStop()
    }

    companion object {
        private const val CHANNEL = "com.xin.flaremusic/player"
    }
}
