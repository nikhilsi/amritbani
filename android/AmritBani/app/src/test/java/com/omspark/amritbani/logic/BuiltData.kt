package com.omspark.amritbani.logic

import com.omspark.amritbani.data.DataService
import java.io.File
import kotlinx.serialization.json.Json

/** The data the build made for the app, which the tests read as the app does (app/build.gradle.kts). */
object BuiltData {
    val folder = File(System.getProperty("appData")!!)
    val service = DataService { File(folder, it).inputStream() }

    /** The repo's own copy, before the build rewrites it. */
    val source = File(System.getProperty("repo")!!, "data/app")
}

/** Reads the JSON the hand-made examples are written in. */
inline fun <reified T> fromJson(text: String): T = Json.decodeFromString(text)
