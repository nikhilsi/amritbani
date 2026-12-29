package com.omspark.amritbani.state

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.logic.Hukamnama
import com.omspark.amritbani.logic.HukamnamaLogic
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json

/**
 * Today's Hukamnama from Sri Harmandir Sahib, as iOS's HukamnamaService.swift. BaniDB gives the day's shabads; the app
 * takes only their date and line IDs and shows the text it carries. The last one is kept, so it still shows offline.
 */
class HukamnamaService(context: Context, private val scope: CoroutineScope) {
    private val prefs = context.getSharedPreferences("amritbani", Context.MODE_PRIVATE)
    private val connectivity = context.getSystemService(ConnectivityManager::class.java)

    var current by mutableStateOf(prefs.getString(KEY, null)?.let { runCatching { Json.decodeFromString<Hukamnama>(it) }.getOrNull() })
        private set
    private var lastFailed by mutableStateOf(false)
    private var lastAnswer by mutableStateOf<Instant?>(null)
    private var lastTry: Instant? = null
    private var asking: Job? = null
    private var waiting: ConnectivityManager.NetworkCallback? = null
    /** A day's Hukamnama fixed for a test: nothing is asked. */
    private var pinned = false

    /** What to say under the one shown, when it isn't today's. */
    val note: HukamnamaLogic.Note? get() = current?.let {
        val now = Instant.now()
        HukamnamaLogic.note(it.isFor(HukamnamaLogic.amritsarDay(now)), lastFailed, lastAnswer, now)
    }

    fun pin(hukamnama: Hukamnama) {
        pinned = true
        current = hukamnama
        lastAnswer = Instant.now()
    }

    /** Ask when the one kept isn't today's in Amritsar, or wasn't the newest. */
    fun refresh(): Job? {
        if (pinned) return null
        asking?.takeIf { it.isActive }?.let { return it }
        val now = Instant.now()
        val hasTodays = current?.let { it.isLatest && it.isFor(HukamnamaLogic.amritsarDay(now)) } ?: false
        if (!HukamnamaLogic.shouldAsk(now, lastTry, lastFailed, current != null, hasTodays)) return null
        return scope.launch {
            lastTry = Instant.now()
            val today = withContext(Dispatchers.IO) { runCatching { fetch() }.getOrNull() }
            lastFailed = today == null
            if (today == null) return@launch askWhenOnline()
            lastAnswer = Instant.now()
            stopWaiting()
            current = today
            prefs.edit().putString(KEY, Json.encodeToString(today)).apply()
        }.also { asking = it }
    }

    private fun fetch(): Hukamnama? {
        val connection = URL("https://api.banidb.com/v2/hukamnamas/today").openConnection() as HttpURLConnection
        connection.connectTimeout = 20_000
        connection.readTimeout = 20_000
        connection.setRequestProperty("Accept", "application/json")
        return try {
            if (connection.responseCode != 200) null else HukamnamaLogic.parse(connection.inputStream.bufferedReader().readText())
        } finally {
            connection.disconnect()
        }
    }

    /** After a failed try: ask again when the internet comes back, not while it's there. */
    private fun askWhenOnline() {
        if (waiting != null || online()) return
        waiting = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
                if (capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) scope.launch {
                    if (waiting == null) return@launch
                    stopWaiting()
                    lastTry = null
                    refresh()
                }
            }
        }.also(connectivity::registerDefaultNetworkCallback)
    }

    private fun online(): Boolean = connectivity.getNetworkCapabilities(connectivity.activeNetwork)
        ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true

    private fun stopWaiting() {
        waiting?.let(connectivity::unregisterNetworkCallback)
        waiting = null
    }

    private companion object { const val KEY = "hukamnama" }
}
