package com.omspark.amritbani

import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.content.res.Configuration
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.data.DataService
import com.omspark.amritbani.data.Recordings
import com.omspark.amritbani.data.Strings
import com.omspark.amritbani.downloads.Downloads
import com.omspark.amritbani.logic.PlaybackLogic
import com.omspark.amritbani.player.Playback
import com.omspark.amritbani.speech.FamilyTiming
import com.omspark.amritbani.speech.FamilyVoices
import com.omspark.amritbani.speech.KirtanModelStore
import com.omspark.amritbani.speech.LearnProgress
import com.omspark.amritbani.state.AppSettings
import com.omspark.amritbani.state.HukamnamaService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** One of everything the screens and the player share, for the life of the process. */
class AmritBaniApp : Application() {
    /** For work that outlives a screen. */
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    /** The texts in the app's language. */
    var strings by mutableStateOf(Strings(emptyMap(), "en"))
        private set
    private lateinit var settingsNow: MutableState<AppSettings>
    val settings: AppSettings get() = settingsNow.value
    val data by lazy { DataService(this) }
    val recordings by lazy { Recordings(this) }
    val family by lazy { FamilyVoices(this) }
    val downloads by lazy { Downloads(this) }
    val playback by lazy { Playback(this) }
    val model by lazy { KirtanModelStore(this) }
    val familyTiming by lazy { FamilyTiming(this) }
    val learnProgress by lazy { LearnProgress(settings.prefs) }
    val hukamnama by lazy { HukamnamaService(this, scope) }

    /**
     * Find by listening, Learn and Add a family voice need about 400 MB while they run. A phone sold as 3 GB reports a
     * little less than that.
     */
    val hasSpeech: Boolean by lazy {
        val memory = ActivityManager.MemoryInfo().also { getSystemService(ActivityManager::class.java).getMemoryInfo(it) }
        memory.totalMem >= 2_500_000_000
    }

    override fun onCreate() {
        super.onCreate()
        strings = Strings.load(this, Strings.chosen(this))
        settingsNow = mutableStateOf(AppSettings(this, strings))
        scope.launch {
            // Also when Android starts the app because a download finished.
            downloads.atLaunch(withContext(Dispatchers.IO) { PlaybackLogic.listedFiles(data.audio, data::book) }?.plus(KirtanModelStore.FILE.file))
        }
    }

    /** Another app language, chosen in Settings. The letters and translation nobody chose follow it. */
    fun changeLanguage(language: String) {
        settings.prefs.edit().putString("appLanguage", language).apply()
        useLanguage(language)
    }

    /** The phone's language changed, and nobody chose one here. */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        Strings.chosen(this).let { if (it != strings.language) useLanguage(it) }
    }

    private fun useLanguage(language: String) {
        strings = Strings.load(this, language)
        settingsNow.value = AppSettings(this, strings)
    }

    /** The voice or length changed: what's loaded takes it, from the same line. */
    fun refreshPlaying() {
        val now = playback.now ?: return
        if (playback.isShabadRecording) return          // it's the same whatever voice or length a bani has
        val key = playback.setKey
        if (key != null) {
            data.library.sets.firstOrNull { it.key == key }?.let { playback.replacePlaylist(recordings.playlist(it)) }
            return
        }
        val next = recordings.forBani(now.baniId)?.track
        if (next?.track == now.track.track) return
        val wasPlaying = playback.isPlaying
        playback.saveNow()
        if (next == null) return playback.stop()
        val timing = recordings.timing(next.track)
        val startAt = playback.places.bani(now.baniId)?.let { PlaybackLogic.resumeTime(it, next.track, timing) } ?: 0.0
        playback.load(next, data.audio.baseUrl, timing, now.baniId, now.title, startAt, wasPlaying)
    }

    companion object {
        fun of(context: Context): AmritBaniApp = context.applicationContext as AmritBaniApp
    }
}
