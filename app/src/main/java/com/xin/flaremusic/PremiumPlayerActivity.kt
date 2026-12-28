package com.xin.flaremusic

import android.content.ComponentName
import android.content.Intent
import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.content.ContentUris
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
                "getLibrary" -> result.success(readDeviceLibrary())
                "playLocal" -> {
                    val uri = call.argument<String>("uri")
                    if (active != null && !uri.isNullOrBlank()) {
                        val metadata = androidx.media3.common.MediaMetadata.Builder().setTitle(call.argument<String>("title")).setArtist(call.argument<String>("artist")).setAlbumTitle(call.argument<String>("album")).build()
                        active.setMediaItem(androidx.media3.common.MediaItem.Builder().setUri(Uri.parse(uri)).setMediaMetadata(metadata).build())
                        active.prepare(); active.play(); result.success(true)
                    } else result.success(false)
                }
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

    private fun readDeviceLibrary(): List<Map<String, Any?>> {
        val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
        if (checkSelfPermission(permission) != PackageManager.PERMISSION_GRANTED) { requestPermissions(arrayOf(permission), 4201); return emptyList() }
        val rows = mutableListOf<Map<String, Any?>>()
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(MediaStore.Audio.Media._ID, MediaStore.Audio.Media.TITLE, MediaStore.Audio.Media.ARTIST, MediaStore.Audio.Media.ALBUM, MediaStore.Audio.Media.DURATION, MediaStore.Audio.Media.ALBUM_ID)
        contentResolver.query(collection, projection, MediaStore.Audio.Media.IS_MUSIC + " != 0", null, MediaStore.Audio.Media.TITLE + " COLLATE NOCASE ASC")?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val albumIdCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol); val albumId = cursor.getLong(albumIdCol)
                rows += mapOf("id" to id.toString(), "uri" to ContentUris.withAppendedId(collection, id).toString(), "title" to cursor.getString(titleCol).orEmpty(), "artist" to cursor.getString(artistCol).orEmpty(), "album" to cursor.getString(albumCol).orEmpty(), "durationMs" to cursor.getLong(durationCol), "artworkUri" to ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId).toString())
            }
        }
        return rows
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
