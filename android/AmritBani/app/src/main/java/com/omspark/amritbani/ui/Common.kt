package com.omspark.amritbani.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.produceState
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import com.omspark.amritbani.AmritBaniApp
import com.omspark.amritbani.R
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

val LocalApp = staticCompositionLocalOf<AmritBaniApp> { error("No app") }

/** A text by its English words, in the app's language (Strings). */
@Composable
fun tr(key: String, vararg args: Any): String = LocalApp.current.strings.text(key, *args)

/** Something read from disk off the main thread, null until it's in. Read again when a key changes. */
@Composable
fun <T> loaded(vararg keys: Any?, read: suspend () -> T?): State<T?> =
    produceState<T?>(null, *keys) { value = withContext(Dispatchers.IO) { read() } }

/**
 * Sant Lipi, made for Gurbani (Shabad OS, SIL Open Font License 1.1). It draws the rare marks in the text that phones'
 * own fonts miss. It's a variable font whose default weight, 100, is too thin to read, so each weight asks for its own.
 */
@OptIn(androidx.compose.ui.text.ExperimentalTextApi::class)
val SantLipi = FontFamily(
    Font(R.font.sant_lipi, FontWeight.Normal, variationSettings = FontVariation.Settings(FontVariation.weight(400))),
    Font(R.font.sant_lipi, FontWeight.Medium, variationSettings = FontVariation.Settings(FontVariation.weight(500))),
)
