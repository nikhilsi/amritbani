package com.omspark.amritbani.speech

import java.io.File
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** The answers the Mac trials' Python gave, in the files the Swift tests read (ios/AmritBaniTests/Fixtures). */
object Fixtures {
    fun read(name: String): JsonObject =
        Json.parseToJsonElement(File(System.getProperty("repo"), "ios/AmritBaniTests/Fixtures/$name").readText()).jsonObject

    /** A file of the built data the app reads. */
    fun appData(path: String): File = File(System.getProperty("appData"), path)
}

fun JsonObject.list(key: String): JsonArray = getValue(key).jsonArray
val JsonElement.text: String get() = jsonPrimitive.content
val JsonElement.number: Double get() = jsonPrimitive.content.toDouble()
val JsonElement.int: Int get() = jsonPrimitive.content.toInt()
val JsonElement.flag: Boolean get() = jsonPrimitive.content.toBooleanStrict()
val JsonElement.texts: List<String> get() = jsonArray.map { it.text }
val JsonElement.numbers: List<Double> get() = jsonArray.map { it.number }

/** The value, or null where the file has null. */
fun <T> JsonElement.orNull(read: (JsonElement) -> T): T? = if (this is JsonNull) null else read(this)
