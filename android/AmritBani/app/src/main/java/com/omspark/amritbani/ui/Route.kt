package com.omspark.amritbani.ui

import kotlinx.serialization.Serializable

/** Where a tap in the app leads. */
@Serializable
sealed interface Route {
    @Serializable data object Home : Route
    @Serializable data object Settings : Route
    @Serializable data object Help : Route
    @Serializable data object About : Route
    @Serializable data object CharacterCheck : Route
    @Serializable data object Downloads : Route
    @Serializable data object Favorites : Route
    /** My recordings, on the Favorites screen (#804). */
    @Serializable data object MyRecordings : Route
    /** A recording of a shabad, on a screen of its own, playing as it opens or not. */
    @Serializable data class Recording(val track: Int, val play: Boolean) : Route
    @Serializable data object Hukamnama : Route
    /** A set of banis, by its key. */
    @Serializable data class Set(val key: String) : Route
    /** A set's player, opened on one of its banis (or on the one playing, or its saved place). */
    @Serializable data class SetPlayer(val key: String, val bani: Int? = null) : Route
    @Serializable data class Bani(val id: Int) : Route
    @Serializable data object AllBanis : Route
    @Serializable data object Raags : Route
    @Serializable data class Raag(val id: Int) : Route
    /** A book page: "G" with an ang, or "D" with a Dasam Granth page. [line] opens it at that line. */
    @Serializable data class Page(val source: String, val number: Int, val line: Int? = null) : Route
    @Serializable data object Dasam : Route
    /** A Dasam Granth composition's page grid, by its start page. */
    @Serializable data class Composition(val page: Int) : Route
}
