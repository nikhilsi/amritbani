package com.omspark.amritbani.data

import android.content.Context
import android.content.res.Configuration
import java.io.InputStream
import java.util.Locale
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.decodeFromStream

/**
 * Every text on screen, looked up by its English words, as the iPhone's String Catalog does (docs/android-spec.md 3.5).
 * The build writes one file per language from that same catalog, so an approved text is the same in both apps.
 */
class Strings(private val texts: Map<String, JsonElement>, val language: String) {
    val isPunjabi get() = language == "pa"
    val isHindi get() = language == "hi"

    /**
     * The text for these English words, with its places filled: `%@` and `%lld` in order, `%1$@` by number. A text with
     * a plural takes its form from the first number. One the file doesn't have stays in English.
     */
    fun text(key: String, vararg args: Any): String {
        val entry = texts[key]
        val form = when (entry) {
            is JsonObject -> {
                val n = args.firstNotNullOfOrNull { (it as? Number)?.toLong() } ?: 0
                val one = if (language == "en") n == 1L else n == 0L || n == 1L
                (entry[if (one) "one" else "other"] ?: entry["other"]) as? JsonPrimitive
            }
            is JsonPrimitive -> entry
            else -> null
        }
        return fill(form?.content ?: key, args)
    }

    fun has(key: String): Boolean = key in texts

    companion object {
        val languages = listOf("en", "pa", "hi")
        private val place = Regex("%(?:(\\d+)\\$)?(?:@|lld|d)|%%")

        fun fill(text: String, args: Array<out Any>): String {
            var next = 0
            return place.replace(text) { m ->
                if (m.value == "%%") "%"
                else {
                    val i = m.groupValues[1].toIntOrNull()?.minus(1) ?: next++
                    args.getOrNull(i)?.toString() ?: m.value
                }
            }
        }

        @OptIn(ExperimentalSerializationApi::class)
        fun read(stream: InputStream, language: String): Strings =
            Strings(stream.use { Json.decodeFromStream<Map<String, JsonElement>>(it) }, language)

        /** The language the app runs in: the one chosen in Settings, else the phone's when it's one of the three. */
        fun chosen(context: Context): String {
            val saved = context.getSharedPreferences("amritbani", Context.MODE_PRIVATE).getString("appLanguage", null)
            if (saved in languages) return saved!!
            val phone = context.resources.configuration.locales
            return (0 until phone.size()).map { phone[it].language }.firstOrNull { it in languages } ?: "en"
        }

        fun load(context: Context, language: String): Strings = read(context.assets.open("Strings/$language.json"), language)

        /** A context whose dates, screen reader and text drawing follow the app's language. */
        fun localized(context: Context, language: String): Context {
            val locale = locale(language)
            Locale.setDefault(locale)
            return context.createConfigurationContext(Configuration(context.resources.configuration).apply { setLocale(locale) })
        }

        fun locale(language: String): Locale = Locale.forLanguageTag(if (language == "en") "en" else "$language-IN")
    }
}
