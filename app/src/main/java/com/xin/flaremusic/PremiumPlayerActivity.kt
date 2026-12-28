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
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch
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
    private var loginResult: MethodChannel.Result? = null


    @Deprecated("Use Activity Result APIs when hosted by ComponentActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != LOGIN_REQUEST_CODE) return
        val cookie = data?.getStringExtra(YouTubeCookieLoginActivity.EXTRA_COOKIE_HEADER)
        val pending = loginResult
        loginResult = null
        if (resultCode == RESULT_OK && !cookie.isNullOrBlank()) {
            lifecycleScope.launch {
                try {
                    if (!YouTubeSessionVerifier.verify(cookie)) {
                        pending?.error("AUTH_FAILED", "YouTube Music session could not be verified.", null)
                        return@launch
                    }
                    YouTubeSessionStore.save(this@PremiumPlayerActivity, cookie)
                    pending?.success(mapOf("connected" to true))
                } catch (error: Exception) {
                    pending?.error("AUTH_FAILED", error.message, null)
                }
            }
        } else {
            pending?.success(mapOf("connected" to false))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            val active = controller
            when (call.method) {
                "getState" -> result.success(active?.let(::playerState) ?: emptyState())
                "getLibrary" -> result.success(readDeviceLibrary())
                "connectAccount" -> {
                    if (loginResult != null) result.error("LOGIN_IN_PROGRESS", "A sign-in window is already open.", null)
                    else {
                        loginResult = result
                        startActivityForResult(Intent(this, YouTubeCookieLoginActivity::class.java), LOGIN_REQUEST_CODE)
                    }
                }
                "getAccountStatus" -> result.success(mapOf("connected" to !YouTubeSessionStore.read(this).isNullOrBlank()))
                "disconnectAccount" -> {
                    YouTubeSessionStore.clear(this)
                    result.success(true)
                }
                "getPlaylists" -> lifecycleScope.launch {
                    try {
                        val cookie = YouTubeSessionStore.read(this@PremiumPlayerActivity)
                            ?: throw IllegalStateException("Connect your YouTube Music account first.")
                        val playlists = YouTubePlaylists.fetchFromMusicSession(cookie)
                        result.success(playlists.map { mapOf("id" to it.id, "title" to it.title, "description" to it.description, "itemCount" to it.itemCount, "thumbnail" to it.thumbnail) })
                    } catch (error: Exception) { result.error("PLAYLISTS_FAILED", error.message, null) }
                }
                "getPlaylistTracks" -> lifecycleScope.launch {
                    try {
                        val cookie = YouTubeSessionStore.read(this@PremiumPlayerActivity)
                            ?: throw IllegalStateException("Connect your YouTube Music account first.")
                        val id = call.argument<String>("playlistId") ?: throw IllegalArgumentException("Missing playlist ID.")
                        val songs = YouTubePlaylists.fetchPlaylistTracks(cookie, id)
                        result.success(songs.map { mapOf("videoId" to it.videoId, "title" to it.title, "artist" to it.artist, "thumbnail" to it.thumbnail) })
                    } catch (error: Exception) { result.error("PLAYLIST_TRACKS_FAILED", error.message, null) }
                }
                "searchOnline" -> lifecycleScope.launch {
                    try {
                        val songs = InnerTubeClient().search(call.argument<String>("query").orEmpty())
                        result.success(songs.map { mapOf("videoId" to it.videoId, "title" to it.title, "artist" to it.author, "duration" to it.duration, "thumbnail" to it.thumbnail) })
                    } catch (error: Exception) { result.error("SEARCH_FAILED", error.message, null) }
                }
                "playOnline" -> lifecycleScope.launch {
                    try {
                        val id = call.argument<String>("videoId") ?: throw IllegalArgumentException("Missing video ID.")
                        val streamUrl = NewPipeAudioResolver.resolve(id)
                        val metadata = androidx.media3.common.MediaMetadata.Builder()
                            .setTitle(call.argument<String>("title"))
                            .setArtist(call.argument<String>("artist"))
                            .setArtworkUri(call.argument<String>("thumbnail")?.let(Uri::parse))
                            .build()
                        val media = androidx.media3.common.MediaItem.Builder()
                            .setUri(streamUrl).setMediaId(id).setMediaMetadata(metadata).build()
                        val player = controller ?: throw IllegalStateException("Player service is not ready.")
                        player.setMediaItem(media)
                        player.prepare()
                        player.play()
                        result.success(true)
                    } catch (error: Exception) { result.error("PLAYBACK_FAILED", error.message, null) }
                }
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
                "toggleShuffle" -> { if (active != null) active.shuffleModeEnabled = !active.shuffleModeEnabled; result.success(active?.shuffleModeEnabled ?: false) }
                "toggleRepeat" -> { if (active != null) active.repeatMode = if (active.repeatMode == androidx.media3.common.Player.REPEAT_MODE_ALL) androidx.media3.common.Player.REPEAT_MODE_OFF else androidx.media3.common.Player.REPEAT_MODE_ALL; result.success(active?.repeatMode == androidx.media3.common.Player.REPEAT_MODE_ALL) }
                "previous" -> { active?.seekToPreviousMediaItem(); result.success(active != null) }
                "seekTo" -> {
                    val position = call.argument<Number>("positionMs")?.toLong()
                    if (active != null && position != null) active.seekTo(position)
                    result.success(active != null && position != null)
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
            "artworkUri" to metadata.artworkUri?.toString(),
            "playing" to player.isPlaying,
            "positionMs" to player.currentPosition,
            "durationMs" to player.duration.takeIf { it >= 0 } ,
            "hasMedia" to (player.mediaItemCount > 0),
            "shuffle" to player.shuffleModeEnabled,
            "repeat" to (player.repeatMode == androidx.media3.common.Player.REPEAT_MODE_ALL)
        )
    }

    private fun emptyState() = mapOf(
        "title" to "", "artist" to "", "album" to "",
        "playing" to false, "positionMs" to 0L,
        "durationMs" to null, "hasMedia" to false, "shuffle" to false, "repeat" to false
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
        private const val LOGIN_REQUEST_CODE = 4202
    }
}
