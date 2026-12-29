package com.omspark.amritbani.state

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.omspark.amritbani.data.Strings
import kotlin.properties.ReadWriteProperty
import kotlin.reflect.KProperty
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.Json

/**
 * The reader's settings, kept under the iPhone's key names (docs/android-spec.md 3.6). Each value is Compose state,
 * saved as it changes. Change them on the main thread.
 *
 * Until someone chooses, the letters and the translation follow the app's language (`strings`): they aren't saved
 * until they're changed, so another app language moves them too.
 */
class AppSettings(context: Context, strings: Strings) {
    val prefs: SharedPreferences = context.getSharedPreferences("amritbani", Context.MODE_PRIVATE)

    var hasSeenOnboarding by saved("hasSeenOnboarding", false)
    var selectedTheme by saved("selectedTheme", "parchment")

    /** In sp, so it follows the phone's own text size. Larger to start on a tablet. */
    var fontSize by saved("fontSize", if (context.resources.configuration.smallestScreenWidthDp >= 600) 24f else 20f)

    /** Roman letters under each line. */
    var showRoman by saved("showRoman", !strings.isPunjabi && !strings.isHindi)

    /** Hindi (Devanagari) letters under each line. */
    var showHindi by saved("showHindi", strings.isHindi)

    /** Which translation shows under each line: "en", "hi", "pu", or "" for none. */
    var translationLanguage by saved("translationLanguage", if (strings.isPunjabi) "pu" else if (strings.isHindi) "hi" else "en")

    /** The preferred translator in each language, by BaniDB key. */
    var preferredTranslators: Map<String, String> by json("preferredTranslators", emptyMap(), MapSerializer(String.serializer(), String.serializer()))

    /** Prof. Sahib Singh's Punjabi word meanings under each line, where BaniDB has them. */
    var showWordMeanings by saved("showWordMeanings", false)

    /** Pause marks (visraam): words colored to show where to pause. */
    var showVisraam by saved("showVisraam", true)

    /** While a recording plays, the word being recited lights up inside the lit line. */
    var highlightWords by saved("highlightWords", true)

    private var length by saved("traditionLength", TraditionLength.SGPC.key)

    /** The tradition length for Rehras, Chaupai, Kirtan Sohila and Aarti. */
    var traditionLength: TraditionLength
        get() = TraditionLength.of(length)
        set(value) { length = value.key }

    /** The voice chosen for each bani (by its ID as text) and book ("book.G"). */
    var preferredVoices: Map<String, Int> by json("preferredVoices", emptyMap(), MapSerializer(String.serializer(), Int.serializer()))

    fun voice(bani: Int): Int? = preferredVoices[bani.toString()]
    fun choose(voice: Int, forKey: String) { preferredVoices = preferredVoices + (forKey to voice) }

    /** Favorite lines by line ID, the newest first. */
    var favoriteLines: List<Int> by json("favoriteLines", emptyList(), ListSerializer(Int.serializer()))

    fun isFavorite(line: Int) = line in favoriteLines
    fun toggleFavorite(line: Int) {
        favoriteLines = if (line in favoriteLines) favoriteLines - line else listOf(line) + favoriteLines
    }

    /** The page follows the recitation and lights its line and word. One switch for every reader. */
    var followAlong by saved("followAlong", true)
    var hasSeenLengthNote by saved("hasSeenLengthNote", false)
    var hasSeenNotChecked by saved("hasSeenNotChecked", false)

    /** "firstLetters", "roman" or "english". */
    var searchMode by saved("searchMode", "firstLetters")

    fun changeFontSize(by: Float) { fontSize = (fontSize + by).coerceIn(FONT_SIZES) }

    private fun <T : Any> saved(key: String, default: T) = object : ReadWriteProperty<Any?, T> {
        @Suppress("UNCHECKED_CAST")
        private var state by mutableStateOf((prefs.all[key]?.takeIf { it::class == default::class } as T?) ?: default)
        override fun getValue(thisRef: Any?, property: KProperty<*>): T = state
        override fun setValue(thisRef: Any?, property: KProperty<*>, value: T) {
            state = value
            prefs.edit().apply {
                when (value) {
                    is Boolean -> putBoolean(key, value)
                    is Float -> putFloat(key, value)
                    is String -> putString(key, value)
                    else -> error("$key can't be saved")
                }
            }.apply()
        }
    }

    private fun <T : Any> json(key: String, default: T, serializer: kotlinx.serialization.KSerializer<T>) = object : ReadWriteProperty<Any?, T> {
        private var state by mutableStateOf(
            prefs.getString(key, null)?.let { runCatching { Json.decodeFromString(serializer, it) }.getOrNull() } ?: default)
        override fun getValue(thisRef: Any?, property: KProperty<*>): T = state
        override fun setValue(thisRef: Any?, property: KProperty<*>, value: T) {
            state = value
            prefs.edit().putString(key, Json.encodeToString(serializer, value)).apply()
        }
    }

    companion object {
        val FONT_SIZES = 16f..34f
    }
}

/** BaniDB's four length flags for the banis whose length varies by tradition. */
enum class TraditionLength(val key: String, val label: String, val detail: String) {
    // The label and detail are looked up with tr().
    SGPC("sgpc", "SGPC", "The Akal Takht (SGPC) standard."),
    MEDIUM("medium", "Medium", "Often read by the Akhand Kirtani Jatha and others."),
    TAKSAL("taksal", "Taksal", "Often read by Damdami Taksal and others."),
    BUDDHA_DAL("buddhaDal", "Buddha Dal", "Longest. Most common in the Buddha Dal.");

    companion object {
        fun of(key: String?): TraditionLength = entries.firstOrNull { it.key == key } ?: SGPC
    }
}
