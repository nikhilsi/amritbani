package com.omspark.amritbani.player

import android.app.PendingIntent
import android.content.Intent
import androidx.annotation.OptIn
import androidx.media3.common.ForwardingSimpleBasePlayer
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.CommandButton
import androidx.media3.session.DefaultMediaNotificationProvider
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.R

/**
 * Keeps the paath playing with the phone locked or another app in front, with Android's media controls on the lock
 * screen and in the notification. The player itself is Playback, in the same process.
 */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        val app = AmritBaniApp.of(this)
        setMediaNotificationProvider(
            DefaultMediaNotificationProvider.Builder(this).build().apply { setSmallIcon(R.drawable.ic_notification) })
        val open = packageManager.getLaunchIntentForPackage(packageName)!!.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        session = MediaSession.Builder(this, app.playback.sessionPlayer)
            .setSessionActivity(PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            // 15 seconds back and forward beside Play, as on the iPhone's lock screen.
            .setMediaButtonPreferences(listOf(
                CommandButton.Builder(CommandButton.ICON_SKIP_BACK_15).setPlayerCommand(Player.COMMAND_SEEK_BACK)
                    .setDisplayName(app.strings.text("Back 15 seconds")).setSlots(CommandButton.SLOT_BACK).build(),
                CommandButton.Builder(CommandButton.ICON_SKIP_FORWARD_15).setPlayerCommand(Player.COMMAND_SEEK_FORWARD)
                    .setDisplayName(app.strings.text("Forward 15 seconds")).setSlots(CommandButton.SLOT_FORWARD).build(),
            ))
            .build()
    }

    /**
     * None when nothing is loaded: Play on headphones can start the service after Android closed the app, and a service
     * with nothing to play would take the app down with it.
     */
    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? =
        session?.takeIf { AmritBaniApp.of(this).playback.now != null }

    /** Swiping the app away stops the paath and saves its place, as on the iPhone. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        AmritBaniApp.of(this).playback.close()
        stopSelf()
    }

    override fun onDestroy() {
        session?.release()              // not the player: it lives as long as the app does
        session = null
        super.onDestroy()
    }
}

/**
 * The player as the lock screen, the notification and headphones see it: their buttons go through Playback, so its
 * rules hold there too. Next and Previous step between a set's banis, and aren't offered in a book.
 */
@OptIn(UnstableApi::class)
class SessionPlayer(exo: ExoPlayer, private val playback: Playback) : ForwardingSimpleBasePlayer(exo) {
    /** Something the buttons depend on changed. */
    fun refresh() = invalidateState()

    override fun getState(): State {
        val state = super.getState()
        val commands = Player.Commands.Builder().addAll(
            Player.COMMAND_PLAY_PAUSE, Player.COMMAND_PREPARE, Player.COMMAND_STOP, Player.COMMAND_SEEK_BACK,
            Player.COMMAND_SEEK_FORWARD, Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM, Player.COMMAND_GET_CURRENT_MEDIA_ITEM,
            Player.COMMAND_GET_TIMELINE, Player.COMMAND_GET_METADATA, Player.COMMAND_GET_AUDIO_ATTRIBUTES, Player.COMMAND_RELEASE,
        )
        if (playback.canSkipBani && playback.hasNextBani) commands.addAll(Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM)
        if (playback.canSkipBani && playback.hasPreviousBani) commands.addAll(Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
        return state.buildUpon().setAvailableCommands(commands.build())
            .setSeekBackIncrementMs(SKIP_MS).setSeekForwardIncrementMs(SKIP_MS).build()
    }

    override fun handleSetPlayWhenReady(playWhenReady: Boolean): ListenableFuture<*> {
        if (playWhenReady) playback.play() else playback.pause()
        return Futures.immediateVoidFuture()
    }

    override fun handlePrepare(): ListenableFuture<*> = Futures.immediateVoidFuture()       // Play prepares what it needs

    override fun handleStop(): ListenableFuture<*> {
        playback.pause()
        return Futures.immediateVoidFuture()
    }

    override fun handleSeek(mediaItemIndex: Int, positionMs: Long, seekCommand: Int): ListenableFuture<*> {
        when (seekCommand) {
            Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM -> playback.nextBani()
            Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM -> playback.previousBani()
            Player.COMMAND_SEEK_BACK -> playback.skip(-SKIP_MS / 1000.0)
            Player.COMMAND_SEEK_FORWARD -> playback.skip(SKIP_MS / 1000.0)
            else -> playback.seek(positionMs / 1000.0)
        }
        return Futures.immediateVoidFuture()
    }

    private companion object { const val SKIP_MS = 15_000L }
}
