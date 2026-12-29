package com.omspark.amritbani.state

import android.content.SharedPreferences
import com.omspark.amritbani.logic.Place
import com.omspark.amritbani.logic.SetPlace
import kotlinx.serialization.json.Json

/** Saved places, one per bani and one per set or book, and what played last (Home's Continue). As iOS's PlaceStore. */
class PlaceStore(private val prefs: SharedPreferences) {
    private inline fun <reified T> read(key: String): T? =
        prefs.getString(key, null)?.let { runCatching { Json.decodeFromString<T>(it) }.getOrNull() }

    fun bani(id: Int): Place? = read("place.bani.$id")

    fun saveBani(id: Int, place: Place) = prefs.edit()
        .putString("place.bani.$id", Json.encodeToString(place)).putInt("place.lastBani", id).apply()

    fun clearBani(id: Int) = prefs.edit().remove("place.bani.$id").apply()

    fun set(key: String): SetPlace? = read("place.set.$key")

    fun saveSet(key: String, place: SetPlace) =
        prefs.edit().putString("place.set.$key", Json.encodeToString(place)).apply()

    fun clearSet(key: String) = prefs.edit().remove("place.set.$key").apply()

    fun markLastSet(key: String?) = prefs.edit().putString("place.lastSet", key).apply()

    /** The set played most recently, if the last thing played was in a set and its place is still saved. */
    val lastSet: String? get() = prefs.getString("place.lastSet", null)?.takeIf { set(it) != null }

    /** The bani played most recently, if its place is still saved. */
    val lastBani: Int? get() = prefs.getInt("place.lastBani", 0).takeIf { it > 0 && bani(it) != null }
}
