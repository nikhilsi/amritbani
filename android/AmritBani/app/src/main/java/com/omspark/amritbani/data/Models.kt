package com.omspark.amritbani.data

import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonPrimitive

// The bundled data written by scripts/build_app_data.py, as iOS's Models/AppData.swift reads it. Short JSON keys keep
// the files small; the names spell them out.

/** version.json */
@Serializable
data class DataVersion(
    @SerialName("data_version") val dataVersion: String,
    @SerialName("fetched_at") val fetchedAt: String,
    @SerialName("built_at") val builtAt: String,
    val lines: Map<String, Int>,
    val banis: Int,
)

/** library.json */
@Serializable
data class Library(
    val sets: List<BaniSet>,
    @SerialName("bani_groups") val baniGroups: List<BaniGroup>,
    val banis: List<BaniSummary>,
    val raags: List<Raag>,
    @SerialName("dasam_compositions") val dasamCompositions: List<DasamComposition>,
    /** Translator names by language, in picker order: [[key, name], ...]. The first is the default. */
    val translators: Map<String, List<List<String>>>,
) {
    /** The translator keys and names for one language, in picker order. */
    fun translatorOptions(language: String): List<Pair<String, String>> =
        translators[language].orEmpty().mapNotNull { if (it.size == 2) it[0] to it[1] else null }
}

@Serializable
data class BaniSet(val key: String, val name: String, val banis: List<Int>)

@Serializable
data class BaniGroup(val key: String, val name: String, val banis: List<Int>)

@Serializable
data class BaniSummary(
    val id: Int,
    /** Gurmukhi name */
    val g: String? = null,
    /** BaniDB's Roman spelling ("japujee saahib") */
    val r: String? = null,
    /** Hindi letters */
    val h: String? = null,
    /** English name from the library file ("Japji Sahib") */
    val e: String? = null,
) {
    val englishName: String get() = e ?: r ?: ""
}

@Serializable
data class DasamComposition(
    val name: String,
    /** The Dasam Granth page where it starts. Most start mid-page. */
    val page: Int,
    /** For "Further compositions" (page 1428): the banis it holds, listed instead of pages. */
    val banis: List<Int>? = null,
)

/** A raag section of Sri Guru Granth Sahib Ji. */
@Serializable
data class Raag(
    val id: Int,
    val g: String? = null,
    /** English name ("Raag Gauri") */
    val e: String? = null,
    /** First and last ang */
    val angs: List<Int>,
) {
    val angRange: IntRange get() {
        val first = angs.firstOrNull() ?: 1
        return first..maxOf(first, angs.lastOrNull() ?: first)
    }
}

/** Where a book line lives: "G" with an ang, or "D" with a Dasam Granth page. */
data class LinePlace(val source: String, val page: Int)

/** index.bin: every line ID with its book and page, sorted by ID, in plain number arrays. */
class LineIndex(val ids: IntArray, private val pages: ShortArray, private val sources: ByteArray) {
    fun locate(id: Int): LinePlace? {
        val i = ids.binarySearch(id)
        return if (i < 0) null else LinePlace(sources[i].toInt().toChar().toString(), pages[i].toInt())
    }
}

/** pages/{G,D}/NNNN.json */
@Serializable
data class Page(val source: String, val page: Int, val lines: List<Line>)

/** One line of Gurbani. `id` is the BaniDB book verse ID. */
@Serializable
data class Line(
    val id: Int,
    /** Gurmukhi */
    val g: String,
    /** Roman letters */
    val r: String,
    /** Hindi letters */
    val h: String,
    /** Pause marks: a word's position from 0 to "v" for a main pause or "y" for a light one. */
    @Serializable(with = VisraamSerializer::class) val v: List<Visraam>? = null,
    /** Shabad ID */
    val s: Int? = null,
    /** Writer ID */
    val w: Int? = null,
    /** Raag ID */
    val rg: Int? = null,
    /** Translations: language, then translator key, then text */
    val t: Map<String, Map<String, String>>? = null,
    /** Punjabi word meanings */
    val pm: String? = null,
)

data class Visraam(val position: Int, val kind: String)

/** A shabad: its book ("G" or "D"), BaniDB's number for it, and its lines in order. */
data class Shabad(val source: String, val number: Int, val lines: List<Line>)

/** [[3, "v"], ...]. BaniDB sends some positions as text ("0"): both are read. */
object VisraamSerializer : KSerializer<List<Visraam>> {
    override val descriptor: SerialDescriptor = ListSerializer(ListSerializer(kotlinx.serialization.serializer<String>())).descriptor
    override fun deserialize(decoder: Decoder): List<Visraam> =
        (decoder as JsonDecoder).decodeJsonElement().jsonArray.mapNotNull { pair ->
            val parts = pair.jsonArray.map { it.jsonPrimitive.content }
            val position = parts.getOrNull(0)?.toIntOrNull() ?: return@mapNotNull null
            parts.getOrNull(1)?.let { Visraam(position, it) }
        }
    override fun serialize(encoder: Encoder, value: List<Visraam>) = error("Only read")
}

/** banis/NNN.json */
@Serializable
data class Bani(val id: Int, val name: BaniName, val lines: List<BaniLine>)

@Serializable
data class BaniName(val g: String? = null, val r: String? = null)

@Serializable
data class BaniLine(
    /** A book verse ID, or 1,000,000 plus a bani verse ID for a line only a bani has. */
    val id: Int? = null,
    /** SGPC, Medium, Taksal, Buddha Dal flags (1 when the line is recited at that length). */
    val len: List<Int>,
    /** 1 or 2 for heading lines, 0 for a line of Gurbani. */
    val hd: Int? = null,
    /** A pauri, verse or stanza. Breaks go where it changes. */
    val pg: Int? = null,
)

/** charset.json: every character in the text, for the font check. */
@Serializable
data class CharEntry(
    val cp: String,
    val char: String,
    val name: String,
    val count: Int,
    @SerialName("example_id") val exampleId: Int,
    @SerialName("example_source") val exampleSource: String,
    @SerialName("example_page") val examplePage: Int,
    @SerialName("example_text") val exampleText: String,
)

// Recordings

/** audio.json: the recordings the app can play. */
@Serializable
data class AudioCatalog(
    /** "https://audio.amritbani.app/"; each track's file is relative to it. */
    @SerialName("base_url") val baseUrl: String,
    val tracks: List<AudioTrack>,
    val books: List<BookAudioSummary> = emptyList(),
)

@Serializable
data class BookAudioSummary(
    /** "sggs-dgs", "dasam-dgs", "sggs-sethi": the file books/<key>.json. */
    val key: String,
    val source: String,
    val voice: String,
    @SerialName("voice_id") val voiceId: Int,
    val recordings: Int,
    val bytes: Long,
    val duration: Double,
    @SerialName("pass_rate") val passRate: Double,
)

/** books/<key>.json: a whole book's recordings in one voice, and where each page starts. */
@Serializable
data class BookAudio(
    val key: String,
    val source: String,
    val voice: String,
    @SerialName("voice_id") val voiceId: Int,
    val recordings: List<BookRecording>,
    /** By page number: [track, seconds, early]. Early is 1 when the start is the lit line before the page's own. */
    @SerialName("page_starts") val pageStarts: Map<String, List<Double>>,
)

@Serializable
data class BookRecording(
    val track: Int,
    val file: String,
    val source: String,
    val duration: Double,
    val bytes: Long,
    /** The first and last lines it recites, as places in the book's line order (the timing rows). */
    @SerialName("first_line") val firstLine: Int? = null,
    @SerialName("last_line") val lastLine: Int,
    /** The first and last page it recites. */
    val pages: List<Int>? = null,
    @SerialName("pass_rate") val passRate: Double,
)

@Serializable
data class AudioTrack(
    val track: Int,
    val bani: Int,
    val voice: String,
    @SerialName("voice_id") val voiceId: Int,
    /** The tradition lengths it recites: "sgpc", "medium", "taksal", "buddhaDal". */
    val lengths: List<String>,
    val file: String,
    val duration: Double? = null,
    val bytes: Long,
    val source: String,
    @SerialName("pass_rate") val passRate: Double,
    /** False for a recording with no line timings: Dukh Bhanjani Sahib, which is sung. */
    val timed: Boolean? = null,
) {
    val isTimed: Boolean get() = timed != false

    /** A whole book's recording, as the player takes it (no bani, no lengths). */
    constructor(book: BookAudio, r: BookRecording) : this(
        track = r.track, bani = 0, voice = book.voice, voiceId = book.voiceId, lengths = emptyList(), file = r.file,
        duration = r.duration, bytes = r.bytes, source = r.source, passRate = r.passRate, timed = true,
    )
}

/** timings/<track>.json: [line ID, start, end, flag, row, then the start of each word after the first]. */
@Serializable
data class TrackTiming(val track: Int? = null, val bani: Int? = null, val lines: List<List<Double>>) {
    val entries: List<TimingEntry> get() = lines.mapNotNull { row ->
        if (row.size < 5) return@mapNotNull null
        TimingEntry(
            lineId = row[0].toInt(), start = row[1], end = row[2], passed = row[3] == 0.0, row = row[4].toInt(),
            wordStarts = if (row.size > 5) listOf(row[1]) + row.drop(5) else emptyList(),
        )
    }
}

data class TimingEntry(
    val lineId: Int,
    val start: Double,
    val end: Double,
    /** It passed its check, so it lights. */
    val passed: Boolean,
    /** The line's place in the bani's full list of lines (all lengths), or in the book's line order. */
    val row: Int,
    /** When each spoken word starts, the first at `start`; empty when the line lights as a whole. */
    val wordStarts: List<Double> = emptyList(),
)
