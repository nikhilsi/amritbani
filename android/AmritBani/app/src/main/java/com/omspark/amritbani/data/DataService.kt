package com.omspark.amritbani.data

import android.content.Context
import com.omspark.amritbani.TestLaunch
import java.io.DataInputStream
import java.io.InputStream
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.decodeFromStream

/**
 * Reads the bundled data (docs/android-spec.md 3.2, 3.3). `open` gives a file's stream by its path under Data/, from the
 * app's assets, or from the build folder in the unit tests. Every read here waits for the disk, so call them off the
 * main thread; what's read is kept for a while. Safe from any thread.
 */
class DataService(private val open: (String) -> InputStream) {
    constructor(context: Context) : this({ context.assets.open("Data/$it") })

    val library: Library by lazy { decode("library.json") }
    val version: DataVersion by lazy { decode("version.json") }
    val audio: AudioCatalog by lazy { decode<AudioCatalog>("audio.json").let { a -> TestLaunch.baseUrl?.let { a.copy(baseUrl = it) } ?: a } }
    val index: LineIndex by lazy { readIndex(open("index.bin")) }

    private val banisById: Map<Int, BaniSummary> by lazy { library.banis.associateBy { it.id } }
    fun baniSummary(id: Int): BaniSummary? = banisById[id]

    private val pages = RecentCache<String, Page>(60)
    private val timings = RecentCache<Int, List<TimingEntry>>(24)
    private val books = RecentCache<String, BookAudio>(3)
    private val baniOnly: Map<String, Line> by lazy { runCatching { decode<Map<String, Line>>("bani_only.json") }.getOrDefault(emptyMap()) }

    /** One ang of Sri Guru Granth Sahib Ji ("G") or one page of the Dasam Granth ("D"). */
    fun page(source: String, number: Int): Page? {
        val key = "$source$number"
        pages[key]?.let { return it }
        return read<Page>("pages/$source/${"%04d".format(java.util.Locale.ROOT, number)}.json")?.also { pages.put(key, it) }
    }

    fun bani(id: Int): Bani? = read("banis/${"%03d".format(java.util.Locale.ROOT, id)}.json")

    /** One line by ID, from its page or the lines only a bani has. */
    fun line(id: Int): Line? {
        if (id >= BANI_ONLY_BASE) return baniOnly[id.toString()]
        val place = index.locate(id) ?: return null
        return page(place.source, place.page)?.lines?.firstOrNull { it.id == id }
    }

    /**
     * The shabad a book line is in: from its page, and from the pages beside it when it runs over. A shabad's lines are
     * next to each other in both books.
     */
    fun shabad(line: Int): Shabad? {
        val place = index.locate(line) ?: return null
        fun lines(page: Int): List<Line> = page(place.source, page)?.lines.orEmpty()
        val here = lines(place.page)
        val number = here.firstOrNull { it.id == line }?.s ?: return null
        var first = place.page
        while (first > 1 && lines(first - 1).lastOrNull()?.s == number) first -= 1
        var last = place.page
        while (lines(last + 1).firstOrNull()?.s == number) last += 1
        return Shabad(place.source, number, (first..last).flatMap(::lines).filter { it.s == number && it.g.isNotEmpty() })
    }

    /** A recording's line timings, in time order. Empty when the file is missing. */
    fun timing(track: Int): List<TimingEntry> {
        timings[track]?.let { return it }
        return (read<TrackTiming>("timings/$track.json")?.entries ?: emptyList()).also { timings.put(track, it) }
    }

    /** A book in one voice, by its key ("sggs-dgs"). */
    fun book(key: String): BookAudio? {
        books[key]?.let { return it }
        return read<BookAudio>("books/$key.json")?.also { books.put(key, it) }
    }

    /** Every character in the text, for the font check. */
    fun charset(): List<CharEntry> = read("charset.json") ?: emptyList()

    fun openRaw(path: String): InputStream = open(path)

    private inline fun <reified T> read(path: String): T? = runCatching { decode<T>(path) }.getOrNull()

    @OptIn(ExperimentalSerializationApi::class)
    private inline fun <reified T> decode(path: String): T = open(path).buffered().use { json.decodeFromStream<T>(it) }

    companion object {
        /** Lines only a bani has are numbered from here: 1,000,000 plus the bani verse ID. */
        const val BANI_ONLY_BASE = 1_000_000

        private val json = Json { ignoreUnknownKeys = true }

        fun readIndex(stream: InputStream): LineIndex = DataInputStream(stream.buffered(1 shl 16)).use { d ->
            val n = d.readInt()
            LineIndex(IntArray(n) { d.readInt() }, ShortArray(n) { d.readShort() }, ByteArray(n) { d.readByte() })
        }
    }
}

/** The last `size` things used, by key. The one used longest ago goes first. Safe from any thread. */
private class RecentCache<K, V>(private val size: Int) {
    private val map = object : LinkedHashMap<K, V>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: Map.Entry<K, V>) = this.size > this@RecentCache.size
    }

    @Synchronized operator fun get(key: K): V? = map[key]
    @Synchronized fun put(key: K, value: V) { map[key] = value }
}
